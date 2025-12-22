// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

/// @title Utils - Utility contract for KingYieldAggregator.
/// @author Michealking (@BuildsWithKing).
/**
 * @notice Created on the 24th of Nov, 2025.
 *
 * @dev    This contract handles custom errors, modifier, `safeTransfer` and `safeTransferFrom`
 *         internal helper function and accepts mistaken ETH transfers.
 */

/// @notice Imports KingClaimMistakenETH contract.
import {KingClaimMistakenETH} from "buildswithking-security/access/guards/KingClaimMistakenETH.sol";
import {IERC20} from "buildswithking-security/tokens/ERC20/interfaces/IERC20.sol";

abstract contract Utils is KingClaimMistakenETH {
    // ================================================= Custom Errors ===========================================
    /// @notice Thrown for zero amount input.
    /// @dev Thrown when a caller inputs zero as amount.
    error ZeroAmount();

    /// @notice Thrown for first deposits less than the minimum.
    /// @dev Thrown when a caller's first deposit is less than the required minimum amount.
    /// @param actualReceived The actual amount of token received.
    /// @param minimumFirstDeposit The required minimum amount for first deposit.
    error MinimumDepositNotMet(uint256 actualReceived, uint256 minimumFirstDeposit);

    /// @notice Thrown for failed token transfers.
    /// @dev Thrown when a caller's deposit / withdrawal fails.
    /// @param amount The amount of token to be transferred.
    error TokenTransferFailed(uint256 amount);

    /// @notice Thrown for insufficient shares balance.
    /// @dev Thrown when a caller tries withdrawing shares greater than their shares balance.
    /// @param userShares The user's shares.
    error InsufficientShares(uint256 userShares);

    /// @notice Thrown for failed strategy manager assignment.
    /**
     * @dev Thrown when the king or admin tries assigning new strategy manager
     * when the old manager still has deployed funds.
     */
    /// @param deployed old strategy manager's total deployed funds.
    error MustWithdrawBeforeChange(uint256 deployed);

    /// @notice Thrown for failed strategy removal.
    /// @dev Thrown when the king or admin tries removing a strategy with deposits.
    /// @param strategy The strategy's address.
    /// @param balance The strategy's balance.
    error MustWithdrawBeforeRemoval(address strategy, uint256 balance);

    /// @notice Thrown for non-existing strategy.
    /// @dev Thrown when the king or admin tries removing a non-existing strategy.
    /// @param strategy The strategy's address.
    error StrategyNotFound(address strategy);

    /// @notice Thrown for failed strategy withdrawal.
    /// @dev Thrown when the vault's withdrawal from the active strategy fails.
    /// @param amount The amount to be withdrawn by the caller.
    /// @param vaultBalance The vault's available balance.
    error StrategyWithdrawalFailed(uint256 amount, uint256 vaultBalance);

    /// @notice Thrown for zero shares input.
    /// @dev Thrown when a caller input's zero as the shares.
    error ZeroSharesInput();

    /// @notice Thrown for zero total shares.
    /// @dev Thrown when the vault's total shares is zero.
    error ZeroTotalShares();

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

    /// @notice Thrown for an already existing strategy.
    /// @dev Thrown when the king or admin tries adding an already existing strategy.
    /// @param strategy The existing strategy's address.
    error StrategyAlreadyExists(address strategy);

    /// @notice Thrown for insufficient strategy withdrawal.
    /// @dev Thrown when withdrawn is less than amount.
    /// @param withdrawn The amount withdrawn from the strategy to the manager.
    /// @param amount The amount requested by the vault.
    error InsufficientWithdrawal(uint256 withdrawn, uint256 amount);

    /// @notice Thrown for the same strategy.
    /// @dev Thrown when fromId is the same as toId.
    error SameStrategy();

    /// @notice Thrown for active rebalancing.
    /// @dev Thrown when the king or admin tries adding a rebalancer when rebalancing is active.
    error ActiveRebalancer();

    /// @notice Thrown for zero deposit on fromId.
    /// @dev Thrown when there's no deposit on the old strategy.
    error NothingToRebalance();

    /// @notice Thrown for unauthorized access.
    /// @dev Thrown when a user or a contract tries performing a restricted operation.
    /// @param caller The caller's address.
    error UnauthorizedAccess(address caller);

    /// @notice Thrown for active rebalancer's cool down.
    /// @dev Thrown when cool down is active on the rebalancer.
    error CooldownIsActive();

    // =============================================== Modifiers ==================================================
    /// @notice Ensures non-zero amount.
    /// @dev Reverts if `amount` is equal zero.
    /// @param amount The amount to be validated.
    modifier validateAmount(uint256 amount) {
        // Revert if `amount` is equal to zero.
        if (amount == 0) {
            revert ZeroAmount();
        }
        _;
    }

    /// @notice Ensures only contract addresses are strategies.
    /// @dev Reverts if the king or admin adds any EOA as strategy.
    /// @param strategy The strategy's address.
    modifier validateStrategy(address strategy) {
        // Revert if strategy is an EOA.
        if (strategy.code.length == 0) {
            revert InvalidAddress(strategy);
        }
        _;
    }

    // ================================================ Internal Helper Functions =================================
    /// @notice Ensures safe token transfers to prevent token loss.
    /// @param token The token's contract address.
    /// @param to The receiver's address.
    /// @param amount The amount of token to be transferred.
    function _safeTransfer(IERC20 token, address to, uint256 amount) internal {
        // Revert if token `transfer` fails.
        (bool success, bytes memory data) =
            address(token).call(abi.encodeWithSelector(token.transfer.selector, to, amount));
        if (!success || data.length != 0 && !abi.decode(data, (bool))) {
            revert TokenTransferFailed(amount);
        }
    }

    /// @notice Ensures safe token transfer from owner to spender.
    /// @param token The token's contract address.
    /// @param from The owner's address.
    /// @param to The spender's address.
    /// @param amount The amount of token to be transferred.
    function _safeTransferFrom(IERC20 token, address from, address to, uint256 amount) internal {
        // Revert if token `transferFrom` fails.
        (bool success, bytes memory data) =
            address(token).call(abi.encodeWithSelector(token.transferFrom.selector, from, to, amount));
        if (!success || data.length != 0 && !abi.decode(data, (bool))) {
            revert TokenTransferFailed(amount);
        }
    }
}
