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

bytes6 constant GH_SWIFT    = bytes6("u4pru0");
bytes6 constant GH_BOUNTY   = bytes6("u4pr00");
bytes6 constant GH_MISMATCH = bytes6("u4qs00");


contract BountyFlowTest is Test {
    VerifierRegistry reg;
    ObservationLog obslog;
    Species1155 sp;
    BountyVault vault;
    MockUSDC usdc;

    address admin = address(this);
    address expert = address(0xE1);
    address sponsor = address(0x5B0);
    address observer = address(0xA11CE);

    function setUp() public {
        reg = new VerifierRegistry(admin);
        obslog = new ObservationLog(admin, reg);
        sp = new Species1155("https://meta.example/{id}.json", obslog, admin);
        obslog.setSpecies1155(address(sp));
        usdc = new MockUSDC();
        vault = new BountyVault(usdc, obslog, reg, admin, address(0xFEE));
        vm.prank(admin); reg.grantRole(reg.EXPERT_ROLE(), expert);

        usdc.mint(sponsor, 1_000_000_000); // 1,000 USDC
        vm.prank(sponsor);
        usdc.approve(address(vault), type(uint256).max);
    }

    function _verify(bytes6 geohash) internal returns (bytes32 obsId) {
        obsId = keccak256(abi.encodePacked("obs-", geohash));
        Types.VerifiedObservation memory v = Types.VerifiedObservation({
            obsId: obsId,
            speciesId: 7,
            time: uint64(block.timestamp),
            geohashPrec: geohash,
            mediaHash: keccak256("media"),
            modelVersion: 12,
            verifier: expert,
            observer: observer
        });
        vm.prank(expert);
        obslog.verify(v);
    }

    function testCreateFundPayout() public {
        BountyVault.Bounty memory p;
        p.gridPrefix = GH_BOUNTY;
        p.gridLen = 4;
        p.speciesId = 7;
        p.requireExpert = true;
        p.perObs = 100_000_000;       // 100 USDC
        p.reviewerStipend = 10_000_000; // 10 USDC
        p.feeBps = 300;               // 3%
        p.capTotal = 0;
        p.start = uint64(block.timestamp - 1);
        p.end = 0;

        vm.prank(sponsor);
        uint256 id = vault.createBounty(p);

        vm.prank(sponsor);
        vault.fund(id, 500_000_000); // 500 USDC

        bytes32 obsId =   _verify(GH_SWIFT);   // different prefix to test only

        uint256 balObsBefore = usdc.balanceOf(observer);
        uint256 balExpBefore = usdc.balanceOf(expert);
        uint256 balFeeBefore = usdc.balanceOf(address(0xFEE));

        vault.claimPayout(id, obsId);

        assertEq(usdc.balanceOf(observer) - balObsBefore, 100_000_000);
        assertEq(usdc.balanceOf(expert) - balExpBefore,   10_000_000);
        assertEq(usdc.balanceOf(address(0xFEE)) - balFeeBefore, 3_300_000);

        vm.expectRevert(Errors.DoubleClaim.selector);
        vault.claimPayout(id, obsId);

        vm.prank(sponsor);
        vault.setActive(id, false);
        vm.prank(sponsor);
        vault.refundUnused(id, sponsor);
        assertGt(usdc.balanceOf(sponsor), 0);
    }

    function testPrefixMismatchReverts() public {
        BountyVault.Bounty memory p;
        p.gridPrefix = bytes6("u4pr00");
        p.gridLen = 4;
        p.perObs = 1;
        vm.prank(sponsor);
        uint256 id = vault.createBounty(p);
        vm.prank(sponsor);
        vault.fund(id, 10);

        bytes32 obsId = _verify(bytes6("u4qs00")); // different prefix
        vm.expectRevert(Errors.PrefixMismatch.selector);
        vault.claimPayout(id, obsId);
    }

    
}
