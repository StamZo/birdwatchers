// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Script.sol";
import {VerifierRegistry} from "../src/VerifierRegistry.sol";
import {ObservationLog} from "../src/ObservationLog.sol";
import {Species1155} from "../src/Species1155.sol";
import {BountyVault} from "../src/BountyVault.sol";
import {MockUSDC} from "../src/mocks/MockUSDC.sol";
import {IERC20} from "openzeppelin/token/ERC20/IERC20.sol";

contract DeployCore is Script {
    function run() external {
        address admin        = vm.envAddress("ADMIN");
        address feeCollector = vm.envAddress("FEE_COLLECTOR");
        string memory baseURI= vm.envString("SPECIES_BASE_URI");

        // Start broadcast with the key passed by CLI (--private-key)
        vm.startBroadcast();

        // USDC: use provided address or deploy a mock
        address usdc = _getOrDeployUSDC();

        // Deploy core stack
        VerifierRegistry reg = new VerifierRegistry(admin);
        ObservationLog log   = new ObservationLog(admin, reg);
        Species1155 sp       = new Species1155(baseURI, log, admin);
        log.setSpecies1155(address(sp));
        BountyVault vault    = new BountyVault(IERC20(usdc), log, reg, admin, feeCollector);

        vm.stopBroadcast();

        console2.log("VerifierRegistry:", address(reg));
        console2.log("ObservationLog  :", address(log));
        console2.log("Species1155     :", address(sp));
        console2.log("BountyVault     :", address(vault));
        console2.log("USDC            :", usdc);
    }

    function _getOrDeployUSDC() internal returns (address) {
        // Optional env—deploy mock if unset or zero
        address maybeUSDC = _envAddressOrZero("USDC_ADDRESS");
        if (maybeUSDC != address(0)) return maybeUSDC;

        MockUSDC mock = new MockUSDC();
        // optionally pre-mint to deployer/admin for quick testing
        mock.mint(msg.sender, 1_000_000e6); // 1M mock USDC
        return address(mock);
    }

    function _envAddressOrZero(string memory key) internal view returns (address) {
        try vm.envAddress(key) returns (address v) {
            return v;
        } catch {
            return address(0);
        }
    }

}
