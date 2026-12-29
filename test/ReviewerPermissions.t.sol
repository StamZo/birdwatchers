// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {VerifierRegistry} from "contracts/src/VerifierRegistry.sol";
import {ObservationLog} from "contracts/src/ObservationLog.sol";
import {Species1155} from "contracts/src/Species1155.sol";
import {BountyVault} from "contracts/src/BountyVault.sol";
import {MockUSDC} from "contracts/src/mocks/MockUSDC.sol";
import {Types} from "contracts/src/utils/Types.sol";
import {Errors} from "contracts/src/utils/Errors.sol";

/// @notice Who may verify observations, and what each role unlocks.
contract ReviewerPermissionsTest is Test {
    bytes6 constant GEOHASH = bytes6("u4pru0");
    uint256 constant SPECIES = 7;

    VerifierRegistry reg;
    ObservationLog obsLog;
    Species1155 sp;
    BountyVault vault;
    MockUSDC usdc;

    address expert = makeAddr("expert");
    address quorum = makeAddr("quorum");
    address stranger = makeAddr("stranger");
    address sponsor = makeAddr("sponsor");
    address observer = makeAddr("observer");

    function setUp() public {
        reg = new VerifierRegistry(address(this));
        obsLog = new ObservationLog(address(this), reg);
        sp = new Species1155("https://meta.example/{id}.json", obsLog, address(this));
        obsLog.setSpecies1155(address(sp));
        usdc = new MockUSDC();
        vault = new BountyVault(usdc, obsLog, reg, address(this), makeAddr("fees"));

        reg.grantRole(reg.EXPERT_ROLE(), expert);
        reg.grantRole(reg.QUORUM_ROLE(), quorum);

        usdc.mint(sponsor, 1_000e6);
        vm.prank(sponsor);
        usdc.approve(address(vault), type(uint256).max);
    }

    function _observation(bytes32 obsId) internal view returns (Types.VerifiedObservation memory) {
        return Types.VerifiedObservation({
            obsId: obsId,
            speciesId: SPECIES,
            time: uint64(block.timestamp),
            geohashPrec: GEOHASH,
            mediaHash: keccak256("media"),
            modelVersion: 1,
            verifier: address(0), // ignored: the contract records msg.sender
            observer: observer
        });
    }

    function _expertOnlyBounty() internal returns (uint256 id) {
        BountyVault.Bounty memory p;
        p.gridPrefix = GEOHASH;
        p.gridLen = 4;
        p.speciesId = SPECIES;
        p.requireExpert = true;
        p.perObs = 100e6;
        vm.startPrank(sponsor);
        id = vault.createBounty(p);
        vault.fund(id, 500e6);
        vm.stopPrank();
    }

    function testStrangerCannotVerify() public {
        vm.prank(stranger);
        vm.expectRevert(bytes("NOT_VERIFIER"));
        obsLog.verify(_observation("obs"));

        assertFalse(obsLog.isVerified("obs"));
        assertEq(obsLog.mintAllowance(observer, SPECIES), 0);
    }

    function testExpertAndQuorumCanVerify() public {
        vm.prank(expert);
        obsLog.verify(_observation("obs-expert"));
        vm.prank(quorum);
        obsLog.verify(_observation("obs-quorum"));

        assertEq(obsLog.get("obs-expert").verifier, expert);
        assertEq(obsLog.get("obs-quorum").verifier, quorum);
    }

    function testRevokedExpertCannotVerify() public {
        reg.revokeRole(reg.EXPERT_ROLE(), expert);

        vm.prank(expert);
        vm.expectRevert(bytes("NOT_VERIFIER"));
        obsLog.verify(_observation("obs"));
    }

    function testExpertOnlyBountyRejectsQuorumObservation() public {
        uint256 id = _expertOnlyBounty();
        vm.prank(quorum);
        obsLog.verify(_observation("obs"));

        vm.expectRevert(Errors.NotAuthorized.selector);
        vault.claimPayout(id, "obs");
        assertEq(usdc.balanceOf(observer), 0);
    }

    function testCannotMintBeyondVerifiedObservations() public {
        vm.prank(expert);
        obsLog.verify(_observation("obs"));

        vm.startPrank(observer);
        sp.mintWithAllowance(SPECIES, 1, observer, "obs");
        vm.expectRevert(bytes("ALLOWANCE_LOW"));
        sp.mintWithAllowance(SPECIES, 1, observer, "obs");
        vm.stopPrank();
    }

    function testOnlyCollectibleContractCanConsumeAllowance() public {
        vm.prank(expert);
        obsLog.verify(_observation("obs"));

        vm.prank(stranger);
        vm.expectRevert(bytes("NOT_1155"));
        obsLog.consumeMintAllowance(observer, SPECIES, 1);
    }
}
