// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

/// @title IStrategyManager - Strategy manager interface for KingYieldAggregator.
/// @author Michealking (@BuildsWithKing).
/**
 * @notice Created on the 20th of Dec, 2025.
 *
 *  @dev  This is a common interface for strategy managers.
 */
interface IStrategyManager {
    // ========================================================= King or Admin's External Write Functions ==============================
    /// @notice Adds new strategy. Callable only by the king or the admin.
    /// @param strategy The strategy's address.
    function addStrategy(address strategy) external;

    /// @notice Removes strategy. Callable only by the king or the admin.
    /// @param strategy The strategy's address.
    function removeStrategy(address strategy) external;

    /// @notice Sets an active strategy. Callable only by the king or the admin.
    /// @param id The strategy's id.
    function setActiveStrategy(uint256 id) external;

    /// @notice Adds the rebalancer's address. Callable only by the king or the admin.
    /// @param _rebalancer The rebalancer's address.
    function addRebalancer(address _rebalancer) external;

    // ======================================================== External Write Functions ============================================
    /// @notice Deposits `amount` into the active strategy.
    /// @param amount The amount of token to be deposited.
    function depositToActive(uint256 amount) external;

    /// @notice Withdraws `amount` from the active strategy back to the caller.
    /// @param amount The amount of token to be withdrawn from the strategy.
    function withdrawFromActive(uint256 amount) external;

    /// @notice Withdraws the entire deposit from the strategy to the vault.
    /// @dev Emergency withdrawal to the vault.
    function emergencyWithdrawAll() external;

    // ========================== Rebalancer's Write Function ===========================================
    /// @notice Rebalances asset from the current strategy id to the best strategy id.
    /// @param fromId The current strategy's id.
    /// @param toId The best strategy's id.
    function rebalanceFromTo(uint256 fromId, uint256 toId) external;

    // ===================================================== External Read Functions =================================================
    /// @notice Returns total deployed strategy funds.
    /// @return Total deployed strategy funds.
    function totalDeployed() external view returns (uint256);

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
