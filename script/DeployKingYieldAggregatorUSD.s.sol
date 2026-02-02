//SPDX-License-Identifier: MIT

/// @author Michealking(@BuildsWithKing).
/// @title DeployKingYieldAggregatorUSD.
/// @notice Created on the 2nd of Feb, 2026.

pragma solidity ^0.8.30;

/// @notice Imports Script from forge standard library and KingYieldAggregatorUSD contract.
import {Script} from "forge-std/Script.sol";
import {KingYieldAggregatorUSD} from "../src/KingYieldAggregatorUSD.sol";

contract DeployKingYieldAggregatorUSD is Script {
    /// @notice Deploys the contract.
    function run() external {
        vm.startBroadcast();
        new KingYieldAggregatorUSD(0x63c013128BF5C7628Fc8B87b68Aa90442AF312aa, 100000000 * 1e18);
        vm.stopBroadcast();
    }
}
