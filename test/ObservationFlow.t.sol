// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {VerifierRegistry} from "contracts/src/VerifierRegistry.sol";
import {ObservationLog} from "contracts/src/ObservationLog.sol";
import {Species1155} from "contracts/src/Species1155.sol";
import {Types} from "contracts/src/utils/Types.sol";


bytes6 constant GH_SWIFT    = bytes6("u4pru0");


contract ObservationFlowTest is Test {
    VerifierRegistry reg;
    ObservationLog obsLog;
    Species1155 sp;

    address admin = address(this);
    address expert = address(0xE1);
    address observer = address(0xA11CE);

    function setUp() public {
        reg = new VerifierRegistry(admin);
        obsLog = new ObservationLog(admin, reg);
        sp = new Species1155("https://meta.example/{id}.json", obsLog, admin);
        obsLog.setSpecies1155(address(sp));
        vm.prank(admin); reg.grantRole(reg.EXPERT_ROLE(), expert);
    }

    function testVerifyAndMint() public {
        bytes32 obsId = keccak256("obs-1");
        Types.VerifiedObservation memory v = Types.VerifiedObservation({
            obsId: obsId,
            speciesId: 1,
            time: uint64(block.timestamp),
            geohashPrec: GH_SWIFT,
            mediaHash: keccak256("media"),
            modelVersion: 12,
            verifier: expert,
            observer: observer
        });

        vm.prank(expert);
        obsLog.verify(v);

        assertEq(obsLog.rep(observer, 1), 1);
        assertEq(obsLog.mintAllowance(observer, 1), 1);

        vm.prank(observer);
        sp.mintWithAllowance(1, 1, observer, obsId);
        assertEq(sp.balanceOf(observer, 1), 1);
    }
}
