// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Pausable} from "openzeppelin/security/Pausable.sol";
import {AccessControl} from "openzeppelin/access/AccessControl.sol";
import {Types} from "./utils/Types.sol";
import {VerifierRegistry} from "./VerifierRegistry.sol";

contract ObservationLog is Pausable, AccessControl {
    using Types for Types.VerifiedObservation;

    bytes32 public constant PAUSER_ROLE = keccak256("PAUSER_ROLE");

    event ObservationVerified(
        bytes32 indexed obsId,
        uint256 indexed speciesId,
        uint64  time,
        bytes6  geohashPrec,
        bytes32 mediaHash,
        uint16  modelVersion,
        address verifier,
        address indexed observer
    );

    struct Compact {
        uint256 speciesId;
        uint64  time;
        bytes6  geohashPrec;
        address verifier;
        address observer;
    }

    VerifierRegistry public immutable REGISTRY;
    address public species1155;

    mapping(bytes32 => Compact) private _verified;
    mapping(address => mapping(uint256 => uint32)) public rep;
    mapping(address => mapping(uint256 => uint32)) public mintAllowance;

    modifier onlyExpertOrQuorum() {
    _onlyExpertOrQuorum();
    _;
}

    function _onlyExpertOrQuorum() internal view {
        if (!(REGISTRY.hasRole(REGISTRY.EXPERT_ROLE(), msg.sender) ||
            REGISTRY.hasRole(REGISTRY.QUORUM_ROLE(), msg.sender))) {
            revert("NOT_VERIFIER");
        }
    }

    modifier onlySpecies1155() {
        _onlySpecies1155();
        _;
    }

    function _onlySpecies1155() internal view {
        require(msg.sender == species1155, "NOT_1155");
    }


    constructor(address admin, VerifierRegistry _registry) {
        _grantRole(DEFAULT_ADMIN_ROLE, admin);
        _grantRole(PAUSER_ROLE, admin);
        REGISTRY = _registry;
    }

    function setSpecies1155(address a) external onlyRole(DEFAULT_ADMIN_ROLE) {
        require(a != address(0), "ZERO_ADDR");
        species1155 = a;
    }

    function pause() external onlyRole(PAUSER_ROLE) { _pause(); }
    function unpause() external onlyRole(PAUSER_ROLE) { _unpause(); }

    function isVerified(bytes32 obsId) external view returns (bool) {
        return _verified[obsId].observer != address(0);
    }

    function get(bytes32 obsId) external view returns (Compact memory c) {
        c = _verified[obsId];
        require(c.observer != address(0), "OBS_NOT_VERIFIED");
    }

    function verify(Types.VerifiedObservation calldata v)
        external
        whenNotPaused
        onlyExpertOrQuorum
    {
        require(v.observer != address(0), "ZERO_OBSERVER");
        require(_verified[v.obsId].observer == address(0), "ALREADY_VERIFIED");

        _verified[v.obsId] = Compact({
            speciesId: v.speciesId,
            time:      v.time,
            geohashPrec: v.geohashPrec,
            verifier:  msg.sender,
            observer:  v.observer
        });

        unchecked {
            rep[v.observer][v.speciesId] += 1;
            mintAllowance[v.observer][v.speciesId] += 1;
        }

        emit ObservationVerified(
            v.obsId,
            v.speciesId,
            v.time,
            v.geohashPrec,
            v.mediaHash,
            v.modelVersion,
            msg.sender,
            v.observer
        );
    }

    function consumeMintAllowance(address observer, uint256 speciesId, uint32 amount)
        external
        onlySpecies1155
        returns (uint32 remaining)
    {
        uint32 a = mintAllowance[observer][speciesId];
        require(a >= amount, "ALLOWANCE_LOW");
        unchecked { mintAllowance[observer][speciesId] = a - amount; }
        return mintAllowance[observer][speciesId];
    }
}
