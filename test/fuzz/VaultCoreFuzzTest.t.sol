// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

/// @title VaultCoreFuzzTest - Fuzz Test contract for VaultCore.
/// @author Michealking (@BuildsWithKing).
/// @notice Created on the 19th of Dec, 2025.

/// @notice Import VaultCoreTest contract.
import {VaultCoreTest} from "../unit/VaultCoreTest.t.sol";

contract VaultCoreFuzzTest is VaultCoreTest {
    // ======================================= Private Helper Function =======================================
    /// @notice Assume users and amount.
    /// @param user The user's address.
    /// @param amount The amount of token deposited.
    function _assume(address user, uint256 amount) private view {
        // Assume user is not the zero, dead, the vault, user1 or user2's address and amount is greater than zero and less than 10000.
        vm.assume(
            user != address(0) && user != address(0xdead) && user != address(s_vaultCore) && user != USER1
                && user != USER2 && amount > 0 && amount < TEN_THOUSAND_MT && amount > MINIMUM_FIRST_DEPOSIT
        );
    }

    // ======================================= Fuzz Test: External Write Functions =============================
    /// @notice Fuzz test to ensure users can successfully deposit tokens.
    /// @param user The user's address.
    /// @param amount The amount of token deposited.
    function testFuzzDeposit_Succeeds(address user, uint256 amount) public {
        // Call the `_assume` private helper function.
        _assume(user, amount);

        // Prank and Fund 10000 token to the user's address.
        vm.prank(KING);
        s_mockTokenTest.transfer(user, TEN_THOUSAND_MT);

        // Prank as user, approve amount and deposit amount to the vault.
        vm.startPrank(user);
        s_mockTokenTest.approve(address(s_vaultCore), amount);
        s_vaultCore.deposit(amount);
        vm.stopPrank();

        // Assert user's token balance is equal to 10000 subtracted by the amount deposited.
        assertEq(s_mockTokenTest.balanceOf(user), TEN_THOUSAND_MT - amount);

        // Assert the user's shares is equal to the amount deposited substrated by the minimum liquidity.
        assertEq(s_vaultCore.s_shares(user), amount - MINIMUM_LIQUIDITY);
    }

    /// @notice Fuzz test to ensure users who deposited tokens can successfully withdraw tokens with interest.
    /// @param user The user's address.
    /// @param amount The amount of token deposited or withdrawn.
    function testFuzzWithdraw_Succeeds(address user, uint256 amount) public {
        // Call the `_assume` private helper function.
        _assume(user, amount);

        // Call the `_assignManager` internal helper function.
        _assignManager();

        // Call the internal `_setActiveStrategy` helper function.
        _setActiveStrategy();

        // Approve, Accrue and Prank as the king.
        vm.startPrank(KING);
        s_mockTokenTest.approve(address(s_aaveStrategyMock), ONE_THOUSAND_MT);
        s_aaveStrategyMock.accrue(ONE_THOUSAND_MT);
        vm.stopPrank();

        // Prank as the king and Fund 10000 token to the user's address.
        vm.prank(KING);
        s_mockTokenTest.transfer(user, TEN_THOUSAND_MT);

        // Prank as user, approve amount and deposit amount to the vault.
        vm.startPrank(user);
        s_mockTokenTest.approve(address(s_vaultCore), amount);
        s_vaultCore.deposit(amount);
        vm.stopPrank();

        // Read the user's balance before withdrawal.
        uint256 balanceBefore = s_mockTokenTest.balanceOf(user);

        // Assign shares.
        uint256 shares = amount - MINIMUM_LIQUIDITY;

        // Prank as user and withdraw back deposited assets.
        vm.prank(user);
        s_vaultCore.withdraw(shares);

        // Read the user's balance after withdrawal.
        uint256 balanceAfter = s_mockTokenTest.balanceOf(user);

        // Assert the user's shares after withdrawal is equal to zero.
        assertEq(s_vaultCore.s_shares(user), 0);

        // Assert the vault's total shares is equal to 1000.
        assertEq(s_vaultCore.s_totalShares(), MINIMUM_LIQUIDITY);

        // Assert the user's balance after withdrawal is greater than their balance before withdrawal.
        assertGt(balanceAfter, balanceBefore);
    }
}
