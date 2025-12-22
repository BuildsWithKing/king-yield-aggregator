// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

/// @title IStrategyManagerRebalancer - Strategy manager interface for Rebalancer.
/// @author Michealking (@BuildsWithKing).
/**
 * @notice Created on the 21st of Dec, 2025.
 *
 *  @dev  This is a common interface for strategy managers.
 */
interface IStrategyManagerRebalancer {
    // ========================== Rebalancer's Write Function ===========================================
    /// @notice Rebalances asset from the current strategy id to the best strategy id.
    /// @dev Emits the event Rebalanced on the Rebalancer performRebalance function.
    /// @param fromId The current strategy's id.
    /// @param toId The best strategy's id.
    function rebalanceFromTo(uint256 fromId, uint256 toId) external;

    // ========================== External Read Functions ===============================================
    /// @notice Returns the active strategy's address.
    /// @return strategy The active strategy's address.
    function activeStrategy() external view returns (address strategy);

    /// @notice Returns the active strategy's Id.
    /// @return id The active strategy's Id.
    function activeStrategyId() external view returns (uint256 id);

    /// @notice Returns the strategy's Annual Percentage Rate (APRs).
    /// @return aprs The strategy's APRs.
    function strategyAPRs() external view returns (uint256[] memory aprs);
}
