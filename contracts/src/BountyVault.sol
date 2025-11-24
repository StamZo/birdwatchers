// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IERC20} from "openzeppelin/token/ERC20/IERC20.sol";
import {SafeERC20} from "openzeppelin/token/ERC20/utils/SafeERC20.sol";
import {Ownable} from "openzeppelin/access/Ownable.sol";
import {Pausable} from "openzeppelin/security/Pausable.sol";
import {ReentrancyGuard} from "openzeppelin/security/ReentrancyGuard.sol";

import {ObservationLog} from "./ObservationLog.sol";
import {VerifierRegistry} from "./VerifierRegistry.sol";
import {Errors} from "./utils/Errors.sol";

contract BountyVault is Ownable, Pausable, ReentrancyGuard {
    using SafeERC20 for IERC20;

    event BountyCreated(uint256 indexed bountyId, address indexed sponsor);
    event Funded(uint256 indexed bountyId, address indexed from, uint256 amount);
    event Payout(
        uint256 indexed bountyId,
        bytes32 indexed obsId,
        address indexed observer,
        address reviewer,
        uint256 observerAmount,
        uint256 reviewerAmount,
        uint256 feeAmount
    );
    event Refunded(uint256 indexed bountyId, address indexed to, uint256 amount);
    event ActiveSet(uint256 indexed bountyId, bool active);

    struct Bounty {
        bytes6  gridPrefix;
        uint64  start;
        uint64  end;
        uint16  feeBps;
        uint8   gridLen;
        uint256 speciesId;
        bool    requireExpert;
        bool    active;

        uint256 perObs;
        uint256 reviewerStipend;
        
        uint256 capTotal;
        uint256 funded;
        uint256 spent;
        address sponsor;
       
        
        
    }

    IERC20 public immutable TOKEN;
    ObservationLog public immutable LOG;
    VerifierRegistry public immutable REG;

    address public feeCollector;
    uint16  public defaultFeeBps = 300; // 3%

    uint256 public bountyCount;
    mapping(uint256 => Bounty) public bounties;
    mapping(uint256 => mapping(bytes32 => bool)) public paid;

    constructor(
        IERC20 token,
        ObservationLog log,
        VerifierRegistry reg,
        address owner_,
        address feeCollector_
    ) {
        if (address(token) == address(0) || address(log) == address(0) || address(reg) == address(0)) {
            revert Errors.ZeroAddress();
        }
        TOKEN = token;
        LOG = log;
        REG = reg;
        feeCollector = feeCollector_;
        _transferOwnership(owner_);
    }

    function setFeeCollector(address a) external onlyOwner {
        if (a == address(0)) revert Errors.ZeroAddress();
        feeCollector = a;
    }

    function setDefaultFeeBps(uint16 bps) external onlyOwner {
        if (bps > 1_000) revert Errors.FeeTooHigh();
        defaultFeeBps = bps;
    }

    function pause() external onlyOwner { _pause(); }
    function unpause() external onlyOwner { _unpause(); }

    function createBounty(Bounty calldata p) external whenNotPaused returns (uint256 id) {
        if (p.gridLen < 1 || p.gridLen > 6) revert Errors.InvalidParams();
        if (p.perObs == 0) revert Errors.InvalidParams();
        id = ++bountyCount;
        Bounty storage b = bounties[id];
        b.gridPrefix     = p.gridPrefix;
        b.gridLen        = p.gridLen;
        b.speciesId      = p.speciesId;
        b.requireExpert  = p.requireExpert;
        b.perObs         = p.perObs;
        b.reviewerStipend= p.reviewerStipend;
        b.feeBps         = p.feeBps == 0 ? defaultFeeBps : p.feeBps;
        b.capTotal       = p.capTotal;
        b.start          = p.start;
        b.end            = p.end;
        b.sponsor        = msg.sender;
        b.active         = true;
        emit BountyCreated(id, msg.sender);
    }

    function setActive(uint256 id, bool active) external {
        Bounty storage b = bounties[id];
        if (msg.sender != b.sponsor && msg.sender != owner()) revert Errors.NotAuthorized();
        b.active = active;
        emit ActiveSet(id, active);
    }

    function fund(uint256 id, uint256 amount) external whenNotPaused nonReentrant {
        Bounty storage b = bounties[id];
        if (b.sponsor == address(0)) revert Errors.NotFound();
        TOKEN.safeTransferFrom(msg.sender, address(this), amount);
        b.funded += amount;
        emit Funded(id, msg.sender, amount);
    }

    function claimPayout(uint256 id, bytes32 obsId) external whenNotPaused nonReentrant {
        Bounty storage b = bounties[id];
        if (b.sponsor == address(0)) revert Errors.NotFound();
        if (!b.active) revert Errors.NotActive();
        if (paid[id][obsId]) revert Errors.DoubleClaim();
        ObservationLog.Compact memory c = LOG.get(obsId); // reverts if not verified

        if (b.start != 0 && c.time < b.start) revert Errors.TimeOutOfRange();
        if (b.end != 0 && c.time >= b.end) revert Errors.TimeOutOfRange();

        if (b.speciesId != 0 && c.speciesId != b.speciesId) revert Errors.SpeciesMismatch();
        if (!_prefixMatch(c.geohashPrec, b.gridPrefix, b.gridLen)) revert Errors.PrefixMismatch();

        if (b.requireExpert && !REG.hasRole(REG.EXPERT_ROLE(), c.verifier)) revert Errors.NotAuthorized();

        uint256 observerAmount = b.perObs;
        uint256 reviewerAmount = b.reviewerStipend;
        uint256 feeAmount = ((observerAmount + reviewerAmount) * b.feeBps) / 10_000;
        uint256 total = observerAmount + reviewerAmount + feeAmount;

        if (b.capTotal != 0 && b.spent + total > b.capTotal) revert Errors.InsufficientFunds();
        if (b.funded < b.spent + total) revert Errors.InsufficientFunds();

        paid[id][obsId] = true;
        b.spent += total;

        if (observerAmount > 0) TOKEN.safeTransfer(c.observer, observerAmount);
        if (reviewerAmount > 0) TOKEN.safeTransfer(c.verifier, reviewerAmount);
        if (feeAmount > 0)      TOKEN.safeTransfer(feeCollector, feeAmount);

        emit Payout(id, obsId, c.observer, c.verifier, observerAmount, reviewerAmount, feeAmount);
    }

    function refundUnused(uint256 id, address to) external nonReentrant {
        Bounty storage b = bounties[id];
        if (b.sponsor == address(0)) revert Errors.NotFound();
        if (msg.sender != b.sponsor) revert Errors.NotAuthorized();
        if (b.active && (b.end == 0 || block.timestamp < b.end)) revert Errors.NotAuthorized();

        uint256 remaining = b.funded - b.spent;
        if (remaining == 0) revert Errors.InsufficientFunds();
        b.funded = b.spent;
        TOKEN.safeTransfer(to, remaining);
        emit Refunded(id, to, remaining);
    }

  function _prefixMatch(bytes6 a, bytes6 b, uint8 n) internal pure returns (bool) {
    if (n == 0 || n > 6) return false;
    // Compare first n characters as raw bytes (no casting/endian issues)
    for (uint8 i = 0; i < n; i++) {
        if (a[i] != b[i]) return false;
    }
    return true;
    }

    

}