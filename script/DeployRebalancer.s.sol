//SPDX-License-Identifier: MIT

/// @author Michealking(@BuildsWithKing).
/// @title DeployRebalancer

pragma solidity ^0.8.30;

/// @notice Imports Script from forge standard library and Rebalancer contract.
import {Script} from "forge-std/Script.sol";
import {Rebalancer} from "../src/Rebalancer.sol";

contract DeployRebalancer is Script {
    /// @notice Deploys the contract.
    function run() external {
        vm.startBroadcast();
        new Rebalancer(
            0x63c013128BF5C7628Fc8B87b68Aa90442AF312aa,
            0x922611b3EF6bE646198a071770e872D8e4cB4560,
            0x1E5435F1aCD56F0c8966889cdbF912296ED83db5
        );
        vm.stopBroadcast();
    }
}
