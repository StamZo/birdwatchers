// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Script.sol";
import {VerifierRegistry} from "../src/VerifierRegistry.sol";
import {ObservationLog} from "../src/ObservationLog.sol";
import {Species1155} from "../src/Species1155.sol";
import {BountyVault} from "../src/BountyVault.sol";
import {MockUSDC} from "../src/mocks/MockUSDC.sol";
import {IERC20} from "openzeppelin/token/ERC20/IERC20.sol";
import {Types} from "../src/utils/Types.sol";
import {console2} from "forge-std/console2.sol";

contract HappyPath is Script {
    // Geohash used in tests
    bytes6 constant GH = bytes6("u4pru0");

    function run() external {
        address admin        = vm.envAddress("ADMIN");
        address feeCollector = vm.envAddress("FEE_COLLECTOR");

        // From your DeployCore logs (or set in .env after deploy)
        address regAddr  = vm.envAddress("VERIFIER_REGISTRY");
        address logAddr  = vm.envAddress("OBSERVATION_LOG");
        address spAddr   = vm.envAddress("SPECIES_1155");
        address vaultAdr = vm.envAddress("BOUNTY_VAULT");
        address usdcAddr = vm.envAddress("USDC_ADDRESS"); // mock from deploy

        // Actors (Anvil accounts)
        address expert      = vm.envAddress("EXPERT");
        uint256 expertPK    = vm.envUint("EXPERT_PK");
        address observer    = vm.envAddress("OBSERVER");
        uint256 observerPK  = vm.envUint("OBSERVER_PK");

        VerifierRegistry reg = VerifierRegistry(regAddr);
        ObservationLog log   = ObservationLog(logAddr);
        Species1155 sp       = Species1155(spAddr);
        BountyVault vault    = BountyVault(vaultAdr);
        IERC20 USDC          = IERC20(usdcAddr);

        // 1) Grant EXPERT role
        vm.startBroadcast(vm.envUint("PRIVATE_KEY")); // admin/deployer key
        reg.grantRole(reg.EXPERT_ROLE(), expert);
        vm.stopBroadcast();

        // 2) Sponsor approves & funds bounty
        // Create bounty
        BountyVault.Bounty memory p;
        p.gridPrefix      = GH;       // bytes6("u4pru0")
        p.gridLen         = 4;
        p.speciesId       = 7;
        p.requireExpert   = true;
        p.perObs          = 100e6;    // 100 USDC (6 decimals)
        p.reviewerStipend = 10e6;     // 10 USDC
        p.feeBps          = 300;      // 3%
        p.capTotal        = 0;        // unlimited until funds run out
        p.start           = uint64(block.timestamp - 1);
        p.end             = 0;        // open-ended
        // sponsor, funded, spent, active are set in createBounty/fund

        vm.startBroadcast(vm.envUint("PRIVATE_KEY"));
        USDC.approve(address(vault), type(uint256).max);
        uint256 bountyId = vault.createBounty(p);
        vault.fund(bountyId, 500e6); // 500 USDC
        vm.stopBroadcast();

        // 3) Expert verifies an observation (simulates reviewer action)
        bytes32 obsId = keccak256(abi.encodePacked("obs-", GH , p.speciesId));
        Types.VerifiedObservation memory v = Types.VerifiedObservation({
            obsId: obsId,
            speciesId: 7,
            time: uint64(block.timestamp),
            geohashPrec: GH,
            mediaHash: keccak256("media"),
            modelVersion: 12,
            verifier: expert,   // not used; msg.sender is authoritative
            observer: observer
        });

        vm.startBroadcast(expertPK);
        log.verify(v);
        vm.stopBroadcast();

        // 4) Anyone can claim payout for that observation (do it as sponsor)
        vm.startBroadcast(vm.envUint("PRIVATE_KEY"));
        vault.claimPayout(bountyId, obsId);
        vm.stopBroadcast();

        // 5) Observer mints collectible with earned allowance
        vm.startBroadcast(observerPK);
        sp.mintWithAllowance(7, 1, observer, obsId);
        vm.stopBroadcast();
        // 6) Log final balances
        console2.log("bountyId:");
        console2.logUint(bountyId);

        console2.log("obsId:");
        console2.logBytes32(obsId);

        console2.log("Observer USDC:");
        console2.logUint(USDC.balanceOf(observer));

        console2.log("Expert   USDC:");
        console2.logUint(USDC.balanceOf(expert));

        console2.log("FeeColl. USDC:");
        console2.logUint(USDC.balanceOf(feeCollector));

        console2.log("Observer 1155 (species 7):");
        console2.logUint(sp.balanceOf(observer, 7));

    }
}
