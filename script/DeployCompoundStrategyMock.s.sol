//SPDX-License-Identifier: MIT

/// @author Michealking(@BuildsWithKing)
/// @title DeployCompoundStrategyMock

pragma solidity ^0.8.30;

/// @notice Imports Script from forge standard library and CompoundStrategyMock mock contract.
import {Script} from "forge-std/Script.sol";
import {CompoundStrategyMock} from "../src/mocks/CompoundStrategyMock.sol";

contract DeployCompoundStrategyMock is Script {
    /// @notice Deploys the contract.
    function run() external {
        vm.startBroadcast();
        new CompoundStrategyMock(0xa20Fd06FA93802c9906e82d02C774aa0a4110E25, 20e16, 0x1E5435F1aCD56F0c8966889cdbF912296ED83db5);
        vm.stopBroadcast();
    }
}
