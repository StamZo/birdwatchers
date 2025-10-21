// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script, console2} from "forge-std/Script.sol";
import {VerifierRegistry} from "../src/VerifierRegistry.sol";
import {ObservationLog} from "../src/ObservationLog.sol";
import {Species1155} from "../src/Species1155.sol";
import {BountyVault} from "../src/BountyVault.sol";
import {IERC20} from "openzeppelin/token/ERC20/IERC20.sol";

contract DeployCore is Script {
    function run() external {
        address admin = vm.envAddress("ADMIN");
        address feeCollector = vm.envAddress("FEE_COLLECTOR");
        address usdc = vm.envAddress("USDC_ADDRESS");
        string memory baseURI = vm.envString("SPECIES_BASE_URI");

        vm.startBroadcast(vm.envUint("PRIVATE_KEY"));
        VerifierRegistry reg = new VerifierRegistry(admin);
        ObservationLog log = new ObservationLog(admin, reg);
        Species1155 sp = new Species1155(baseURI, log, admin);
        log.setSpecies1155(address(sp));
        BountyVault vault = new BountyVault(IERC20(usdc), log, reg, admin, feeCollector);
        vm.stopBroadcast();

        console2.log("Registry:", address(reg));
        console2.log("Log:", address(log));
        console2.log("Species1155:", address(sp));
        console2.log("BountyVault:", address(vault));
    }
}
