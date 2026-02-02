//SPDX-License-Identifier: MIT

/// @author Michealking(@BuildsWithKing)
/// @title DeployAaveStrategyMock

pragma solidity ^0.8.30;

/// @notice Imports Script from forge standard library and AaveStrategyMock mock contract.
import {Script} from "forge-std/Script.sol";
import {AaveStrategyMock} from "../src/mocks/AaveStrategyMock.sol";

contract DeployAaveStrategyMock is Script {
    /// @notice Deploys the contract.
    function run() external {
        vm.startBroadcast();
        new AaveStrategyMock(0xa20Fd06FA93802c9906e82d02C774aa0a4110E25, 10e16, 0x1E5435F1aCD56F0c8966889cdbF912296ED83db5);
        vm.stopBroadcast();
    }
}
