// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

/// @title MockTokenTest - Mock token test contract for kingYieldAggregator.
/// @author Michealking (@BuildsWithKing).
/**
 * @notice Created on the 10th of Dec, 2025.
 *
 *  @dev  ERC20 mock token test contract. Deploy first and credit users.
 */

/// @notice Imports KingERC20 contract.
import {KingERC20} from "buildswithking-security/tokens/ERC20/KingERC20.sol";

contract MockTokenTest is KingERC20 {
    // ---------------------------------------------------- Constructor -----------------------------------------------------------
    /// @notice Assigns the king, and token's information at deployment.
    /// @dev Sets the king, token's name, symbol, initial supply at deployment. Mints the initial supply to the king upon deployment.
    /// @param king_ The king's address.
    constructor(address king_) KingERC20(king_, "MockToken", "MT", 100000000 * 1e18) {}
}
