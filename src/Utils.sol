// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

/// @title Utils (Utility contract for KingYieldAggregator).
/// @author Michealking (@BuildsWithKing).
/**
 * @notice Created on the 24th of Nov, 2025.
 *
 * @dev    This contract handles custom errors, modifier, and accepts mistaken ETH transfers.
 */

/// @notice Imports KingClaimMistakenETH contract.
import {KingClaimMistakenETH} from "buildswithking-security/access/guards/KingClaimMistakenETH.sol";

abstract contract Utils is KingClaimMistakenETH {
    // ================================================= Custom Errors ===========================================
    /// @notice Thrown for insufficient shares balance.
    /// @dev Thrown when a caller tries withdrawing shares greater than their shares balance.
    /// @param userShares The user's shares.
    error InsufficientShares(uint256 userShares);

    /// @notice Thrown for insufficient vault's balance.
    /// @dev Thrown when a caller's withdrawing amount is greater than the vault's balance.
    /// @param vaultBalance The vault's balance.
    error InsufficientVaultBalance(uint256 vaultBalance);

    /// @notice Thrown for failed strategy withdrawal.
    /// @dev Thrown when the vault's withdrawal from the active strategy fails.
    /// @param amount The amount to be withdrawn by the caller.
    /// @param vaultBalance The vault's available balance.
    error StrategyWithdrawalFailed(uint256 amount, uint256 vaultBalance);

    /// @notice Thrown for zero shares input.
    /// @dev Thrown when a caller input's zero as the shares.
    /// @param shares The zero shares input.
    error ZeroSharesInput(uint256 shares);

    /// @notice Thrown for invalid id.
    /// @dev Thrown when the king or admin inputs an invalid id.
    /// @param id The invalid id.
    error InvalidId(uint256 id);

    /// @notice Thrown for zero active strategy.
    /// @dev Thrown when there's no active strategy.
    error NoActiveStrategy();

    /// @notice Thrown for zero strategy. 
    /// @dev Thrown when there's no strategy on the strategy manager. 
    error ZeroStrategies();

    /// @notice Thrown for unauthorized access.
    /// @dev Thrown when a user or a contract tries performing only vault operation.
    /// @dev caller The caller's address.
    error UnauthorizedAccess(address caller);

    /// @notice Thrown for active rebalancer's cool down. 
    /// @dev Thrown when cool down is active on the rebalancer. 
    error CooldownIsActive();

    // =============================================== Modifier ==================================================
    /// @notice Ensures non-zero amount.
    /// @dev Custom error `AmountTooLow` inherited from `KingClaimMistakenETH`.
    /// @param amount The amount to be validated.
    modifier validateAmount(uint256 amount) {
        // Revert if `amount` is equal to zero.
        if (amount == 0) {
            revert AmountTooLow();
        }
        _;
    }
}
