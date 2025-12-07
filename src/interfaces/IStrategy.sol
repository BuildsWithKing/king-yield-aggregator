// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

/// @title IStrategy (Strategy interface for KingYieldAggregator).
/// @author Michealking (@BuildsWithKing).
/**
 * @notice Created on the 24th of Nov, 2025.
 *
 *  @dev  This is a common interface each strategy must implement.
 */
interface IStrategy {
    // ==================================================== External Write Functions ===================================
    /// @notice Deposits `amount` into the strategy.
    /// @param amount The `amount` to be deposited.

    function deposit(uint256 amount) external;

    /// @notice Withdraws `amount` from the strategy to the caller.
    /// @param amount The `amount` to be withdrawn.
    /// @return The actual withdrawn amount.
    function withdraw(uint256 amount) external returns (uint256);

    // ==================================================== External Read Functions ====================================
    /// @notice Returns the total assets currently managed by the strategy.
    /// @return The total assets managed by the strategy.
    function totalAssets() external view returns (uint256);

    /// @notice Returns the current APR (scaled by 1e18) as reported by the strategy.
    /// @return The current APR reported by the strategy.
    function currentAPR() external view returns (uint256);

    /// @notice Returns the strategy's name.
    /// @return The strategy's name.
    function name() external view returns (string memory);
}
