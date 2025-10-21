// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script, console2} from "forge-std/Script.sol";
import {BountyVault} from "../src/BountyVault.sol";

contract DeployBounty is Script {
    function run() external {
        address vaultAddr = vm.envAddress("BOUNTY_VAULT");
        uint256 fundAmount = vm.envUint("FUND_AMOUNT");
        BountyVault vault = BountyVault(vaultAddr);

        BountyVault.Bounty memory p;
        p.gridPrefix = bytes6(vm.envBytes("GRID_PREFIX"));
        p.gridLen = uint8(vm.envUint("GRID_LEN"));
        p.speciesId = vm.envUint("SPECIES_ID");
        p.requireExpert = vm.envBool("REQUIRE_EXPERT");
        p.perObs = vm.envUint("PER_OBS");
        p.reviewerStipend = vm.envUint("REVIEW_STIPEND");
        p.feeBps = uint16(vm.envUint("FEE_BPS"));
        p.capTotal = vm.envUint("CAP_TOTAL");
        p.start = uint64(vm.envUint("START_TS"));
        p.end = uint64(vm.envUint("END_TS"));

        vm.startBroadcast(vm.envUint("PRIVATE_KEY"));
        uint256 id = vault.createBounty(p);
        vault.fund(id, fundAmount);
        vm.stopBroadcast();

        console2.log("Bounty ID:", id);
    }
}
