// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

/// @title IStrategyManagerVault - Strategy manager interface for VaultCore.
/// @author Michealking (@BuildsWithKing).
/**
 * @notice Created on the 21st of Dec, 2025.
 *
 *  @dev  This is a common interface for strategy managers.
 */
interface IStrategyManagerVault {
    // ======================================================== External Write Functions ============================================
    /// @notice Deposits amount into the active strategy. Callable only by the vault.
    /// @param amount The amount of token to be deposited.
    function depositToActive(uint256 amount) external;

    /// @notice Withdraws amount from the active strategy back to the caller. Callable only by the vault.
    /// @param amount The amount of token to be withdrawn from the strategy.
    function withdrawFromActive(uint256 amount) external;

    // ===================================================== External Read Function =================================================
    /// @notice Returns total deployed strategy funds.
    /// @return Total deployed strategy funds.
    function totalDeployed() external view returns (uint256);
}
