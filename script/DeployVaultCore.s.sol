//SPDX-License-Identifier: MIT

/// @author Michealking(@BuildsWithKing)
/// @title DeployVaultCore

pragma solidity ^0.8.30;

/// @notice Imports Script from forge standard library and VaultCore contract.
import {Script} from "forge-std/Script.sol";
import {VaultCore} from "../src/VaultCore.sol";

contract DeployVaultCore is Script {
    /// @notice Deploys the contract.
    function run() external {
        vm.startBroadcast();
        new VaultCore(
            0x63c013128BF5C7628Fc8B87b68Aa90442AF312aa,
            0x922611b3EF6bE646198a071770e872D8e4cB4560,
            0xa20Fd06FA93802c9906e82d02C774aa0a4110E25
        );
        vm.stopBroadcast();
    }
}
