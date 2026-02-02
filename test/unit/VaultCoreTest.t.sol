// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

/// @title VaultCoreTest - Test contract for VaultCore.
/// @author Michealking (@BuildsWithKing).
/// @notice Created on the 10th of Dec, 2025.

/// @notice Imports BaseTest, VaultTypes, VaultCore, ManagerTypes, KingClaimMistakenETH, Utility and BadTokenTest contract.
import {BaseTest} from ".././BaseTest.t.sol";
import {VaultTypes} from "../../src/types/VaultTypes.sol";
import {VaultCore} from "../../src/VaultCore.sol";
import {ManagerTypes} from "../../src/types/ManagerTypes.sol";
import {KingClaimMistakenETH} from "buildswithking-security/access/guards/KingClaimMistakenETH.sol";
import {Utils} from "../../src/Utils.sol";
import {BadTokenTest} from ".././BadTokenTest.t.sol";

contract VaultCoreTest is BaseTest {
    // =========================================== Unit Test: Constructor ================================================
    /// @notice Test to ensure constructor sets the king, admin and asset address at deployment.
    function testConstructor_Succeeds() public view {
        // Assert the contract king is equal to KING.
        assertEq(s_vaultCore.s_king(), KING);

        // Assert the contract's admin is equal to ADMIN.
        assertEq(s_vaultCore.s_vaultAdmin(), ADMIN);

        // Assert the contract's asset is equal to mockToken.
        assertEq(address(s_vaultCore.i_asset()), address(s_mockTokenTest));
    }

    // =========================================== Unit Test: King External Write Function ============================
    /// @notice Test to ensure the king can assign a new admin.
    function testAssignAdmin_Succeeds() public {
        // Prank as king and assign a new admin.
        vm.prank(KING);
        s_vaultCore.assignAdmin(NEWADMIN);

        // Assert the old admin is no longer the admin.
        assert(s_vaultCore.s_vaultAdmin() != ADMIN);

        // Assert the contract's admin is equal to NEWADMIN.
        assertEq(s_vaultCore.s_vaultAdmin(), NEWADMIN);
    }

    /// @notice Test to ensure only the king can assign a new admin.
    function testAssignAdmin_Reverts() public {
        // Should revert since ADMIN isn't the king
        vm.expectRevert();
        vm.prank(ADMIN);
        s_vaultCore.assignAdmin(USER3);
    }

    // =========================================== Unit Test: King or Admin's External Write Functions ===============
    /// @notice Test to ensure the king or the admin can assign a strategy manager.
    function testAssignStrategyManager_Succeeds() public {
        // Prank and assign strategy manager as the admin.
        vm.prank(ADMIN);
        s_vaultCore.assignStrategyManager(address(s_strategyManager));

        // Assert the contract strategy manager is equal to strategyManager.
        assertEq(address(s_vaultCore.s_strategyManager()), address(s_strategyManager));
    }

    /// @notice Test to ensure the king or the admin can't assign the same strategy manager.
    function testAssignStrategyManager_IgnoresSameManager() public {
        // Prank and assign strategy manager as the admin.
        vm.prank(ADMIN);
        s_vaultCore.assignStrategyManager(address(s_strategyManager));

        // Prank and assign strategy manager as the king.
        vm.prank(KING);
        s_vaultCore.assignStrategyManager(address(s_strategyManager));

        // Assert the contract strategy manager is stil the strategyManager.
        assertEq(address(s_vaultCore.s_strategyManager()), address(s_strategyManager));
    }

    /// @notice Test to ensure the zero address, the vault contract address or an EOA can't be the strategy manager.
    function testAssignStrategyManager_RevertsInvalidAddress() public {
        // Revert since the zero address can't be the manager.
        vm.expectRevert(abi.encodeWithSelector(KingClaimMistakenETH.InvalidAddress.selector, ZERO));
        vm.prank(KING);
        s_vaultCore.assignStrategyManager(ZERO);

        // Revert since the vault's address can't be the manager.
        vm.expectRevert(abi.encodeWithSelector(KingClaimMistakenETH.InvalidAddress.selector, s_vaultCore));
        vm.prank(KING);
        s_vaultCore.assignStrategyManager(address(s_vaultCore));

        // Revert since USER3's address is not a contract address.
        vm.expectRevert(abi.encodeWithSelector(KingClaimMistakenETH.InvalidAddress.selector, USER3));
        vm.prank(KING);
        s_vaultCore.assignStrategyManager(USER3);
    }

    /**
     * @notice Test to ensure the king or the admin can't change the strategy manager's address
     *             while it still has deployed funds.
     */
    function testAssignStrategyManager_RevertsMustWithdrawBeforeChange() public {
        // Call the internal `_setActiveStrategy` helper function.
        _setActiveStrategy();

        // Call the internal `_assignManagerAndDeposit` helper function.
        _assignManagerAndDeposit();

        // Revert since the old strategy manager still has deposited funds on the aave strategy.
        vm.expectRevert(
            abi.encodeWithSelector(Utils.MustWithdrawBeforeChange.selector, s_aaveStrategyMock.totalAssets())
        );
        vm.prank(ADMIN);
        s_vaultCore.assignStrategyManager(address(s_dummyContract));
    }

    // =========================================== Unit Test: External Write Functions ================================
    /// @notice Test users can deposit token to the vault.
    function testDeposit_Succeeds() public {
        // Call the internal `depositAsUser1` helper function.
        _depositAsUser1();

        // Assert user1's token balance is equal to zero.
        assertEq(s_mockTokenTest.balanceOf(USER1), 0);

        // Assert 1000 mock token is greater than user1's share (Due to the `1_000` minimum liquidity substraction). 
        assertGt(ONE_THOUSAND_MT, s_vaultCore.s_shares(USER1));

        // Call the internal `depositAsUser2` helper function.
        _depositAsUser2();

        // Assert user2's share is equal to 1000.
        assertEq(s_vaultCore.s_shares(USER2), ONE_THOUSAND_SHARES);

        // Assert the vault's total shares is greater than user1 + user2's shares.
        assertGt(s_vaultCore.s_totalShares(), s_vaultCore.s_shares(USER1) + s_vaultCore.s_shares(USER2));

        // Assert the vault's balance is equal to 2000 mt tokens.
        assertEq(s_mockTokenTest.balanceOf(address(s_vaultCore)), ONE_THOUSAND_MT * 2);
    }

    /// @notice Test to ensure the first depositor can't deposit amount less than the minimum deposit.
    function testDeposit_RevertMinimumDepositNotMet() public {
        // Revert since user3's deposit is not equal to 1e18.
        vm.expectRevert(
            abi.encodeWithSelector(Utils.MinimumDepositNotMet.selector, LESS_THAN_MINIMUM, MINIMUM_FIRST_DEPOSIT)
        );
        vm.prank(USER2);
        s_vaultCore.deposit(LESS_THAN_MINIMUM);
    }

    /// @notice Test to ensure the first depositor can deposit the minimum amount.
    function testDeposit_SucceedsWithMinimumFirstDeposit() public {
        // Prank and deposit asset as user1.
        vm.prank(USER1);
        s_vaultCore.deposit(MINIMUM_FIRST_DEPOSIT);

        // Assert the deposit is greater than user1's share (Due to the `1_000` minimum liquidity substraction). 
        assertGt(MINIMUM_FIRST_DEPOSIT, s_vaultCore.s_shares(USER1));
    }

    /// @notice Test to ensure only the first depositor is required to meet the minimum deposit criteria.
    function testDeposit_SecondDepositNoMinimum() public {
        // Prank and deposit asset as user2.
        vm.prank(USER2);
        s_vaultCore.deposit(MINIMUM_FIRST_DEPOSIT);

        // Prank and deposit asset as user1.
        vm.prank(USER1);
        s_vaultCore.deposit(LESS_THAN_MINIMUM);

        // Assert user1's share is equal to 0.999e18.
        assertEq(s_vaultCore.s_shares(USER1), LESS_THAN_MINIMUM);

        // Assert the vault's total shares is greater than user1 + user2's shares.
        assertGt(s_vaultCore.s_totalShares(), s_vaultCore.s_shares(USER1) + s_vaultCore.s_shares(USER2));
    }

    /// @notice Test to ensure users can't deposit zero token.
    function testDeposit_RevertsZeroAmount() public {
        // Revert since users can't deposit zero.
        vm.expectRevert(Utils.ZeroAmount.selector);
        vm.prank(USER1);
        s_vaultCore.deposit(0);
    }

    /// @notice Test to ensure users can't deposit when contract is paused.
    function testDeposit_Reverts() public {
        // Prank and pause contract as the king.
        vm.prank(KING);
        s_vaultCore.pauseContract();

        // Revert since the contract is paused.
        vm.expectRevert();
        vm.prank(USER2);
        s_vaultCore.deposit(ONE_THOUSAND_MT);
    }

    /// @notice Test to ensure only users who has approved asset transfer can deposit token into the vault.
    function testDeposit_RevertsTokenTransferFailed() public {
        // Revert since user3 haven't approved vault to spend 1000 token.
        vm.expectRevert(abi.encodeWithSelector(Utils.TokenTransferFailed.selector, ONE_THOUSAND_MT));
        vm.prank(USER3);
        s_vaultCore.deposit(ONE_THOUSAND_MT);
    }

    ///@notice Test to ensure users can withdraw exact or part deposit when no yield occured.
    function testWithdraw_Succeeds() public {
        // Call the internal assign strategy manager helper function. 
        _assignManager();

        // Emit the event ActiveStrategyChanged, prank and set active strategy as the admin.
        vm.expectEmit(true, true, true, false);
        emit ManagerTypes.ActiveStrategyChanged(0, 2);
        vm.prank(ADMIN);
        s_strategyManager.setActiveStrategy(2);

        // Call the internal `depositAsUser1` helper function.
        _depositAsUser1();

        // Call the internal `depositAsUser2` helper function.
        _depositAsUser2();

        // Call the internal `_withdrawAsUser1` function.
        _withdrawAsUser1();

        // Assert user1's shares balance is equal to zero.
        assertEq(s_vaultCore.s_shares(USER1), 0);

        // Assert user1's token balance is less than or equal to 1000.
        assertLe(s_mockTokenTest.balanceOf(USER1), ONE_THOUSAND_MT);

        // Assert user2's shares balance is equal to 1000.
        assertEq(s_vaultCore.s_shares(USER2), ONE_THOUSAND_SHARES);

        // Call the internal `_withdrawAsUser2` function.
        _withdrawAsUser2();

        // Assert user2's shares balance is equal to 500 after withdrawal.
        assertEq(s_vaultCore.s_shares(USER2), FIVE_HUNDRED_SHARES);

        // Assert user2's token balance is equal to 500.
        assertEq(s_mockTokenTest.balanceOf(USER2), FIVE_HUNDRED_MT);
    }

    /// @notice Test to ensure users with no deposit can't withdraw.
    function testWithdraw_RevertsInsufficientShares() public {
        // Revert since the king has zero minted shares.
        vm.expectRevert(abi.encodeWithSelector(Utils.InsufficientShares.selector, 0));
        vm.prank(KING);
        s_vaultCore.withdraw(ONE_THOUSAND_SHARES);
    }

    /// @notice Test to ensure users can't withdraw zero shares.
    function testWithdraw_RevertsZeroSharesInput() public {
        // Revert since user1 can't withdraw zero shares.
        vm.expectRevert(Utils.ZeroSharesInput.selector);
        vm.prank(USER1);
        s_vaultCore.withdraw(0);
    }

    /// @notice Test to ensure users can't withdraw bad tokens from the strategy.
    function testWithdraw_RevertsTokenTransferFailed() public {
        // Assign badToken.
        BadTokenTest badToken;

        // Create a new instance of BadTokenTest.
        badToken = new BadTokenTest(USER3);

        // Create a new instance of vaultCore.
        vm.prank(KING);
        s_vaultCore = new VaultCore(KING, ADMIN, address(badToken));

        // Assign tenThousandBT.
        uint256 tenThousandBT = 10000e18;

        // Prank as user3 and approve the contract to spend the specific amount on your behalf.
        vm.prank(USER3);
        badToken.approve(address(s_vaultCore), tenThousandBT);

        // Deposit Token into the vault as user3.
        vm.prank(USER3);
        s_vaultCore.deposit(tenThousandBT);

        // Revert since user3 can't withdraw a bad token from the vault.
        vm.expectRevert(abi.encodeWithSelector(Utils.TokenTransferFailed.selector, tenThousandBT - MINIMUM_LIQUIDITY));
        vm.prank(USER3);
        s_vaultCore.withdraw(tenThousandBT - MINIMUM_LIQUIDITY);
    }

    /// @notice Test to ensure withdraw never hits zero total shares.
    function testWithdraw_NeverHitsZeroTotalShares() public {
        // Call the internal `depositAsUser1` helper function.
        _depositAsUser1();

        // Prank and withdraw all as user1.
        vm.prank(USER1);
        s_vaultCore.withdrawAll();

        assertEq(s_vaultCore.s_totalShares(), MINIMUM_LIQUIDITY);
    }

    /// @notice Test to ensure the vault can withdraw from the active strategy when balance is low.
    function testVaultWithdrawsFromStrategy_Succeeds() public {
        // Call the internal `_setActiveStrategy` helper function.
        _setActiveStrategy();

        // Call the internal `_assignManagerAndDeposit` helper function.
        _assignManagerAndDeposit();

        // Assert aave strategy mock received user1 and user2's deposit.
        assertEq(s_aaveStrategyMock.totalAssets(), ONE_THOUSAND_MT * 2);

        // Call the internal `_withdrawAsUser2` function.
        _withdrawAsUser2();

        // Assert user2's shares balance is equal to 500 after withdrawal.
        assertEq(s_vaultCore.s_shares(USER2), FIVE_HUNDRED_SHARES);

        // Assert user1's shares balance is equal to 1000 substracted by minimum liquidity.
        assertEq(s_vaultCore.s_shares(USER1), ONE_THOUSAND_SHARES - MINIMUM_LIQUIDITY);

        // Assert the vault total shares is equal to user1's shares + user2's shares.
        assertEq(s_vaultCore.s_totalShares(), ONE_THOUSAND_SHARES + FIVE_HUNDRED_SHARES);
    }

    /// @notice Test to ensure failed strategy withdrawal reverts.
    function testWithdrawAll_RevertsStrategyWithdrawalFailed() public {
        // Call the internal `_setActiveStrategy` helper function.
        _setActiveStrategy();

        // Call the internal `_assignManagerAndDeposit` helper function.
        _assignManagerAndDeposit();

        // Prank and Force strategy to fail as the king.
        vm.prank(KING);
        s_aaveStrategyMock.setShouldRevertWithdraw(true);

        // Revert since the strategy withdrawal failed.
        vm.expectRevert(abi.encodeWithSelector(Utils.StrategyWithdrawalFailed.selector, FIVE_HUNDRED_SHARES, 0));
        vm.prank(USER1);
        s_vaultCore.withdraw(FIVE_HUNDRED_SHARES);
    }

    /// @notice Test to ensure users can withdraw their entire deposit.
    function testWithdrawAll_Succeeds() public {
        // Call the internal `depositAsUser1` helper function.
        _depositAsUser1();

        // Withdraw entire balance as user1.
        vm.prank(USER1);
        s_vaultCore.withdrawAll();

        // Assert user1's token balance is less than 1000.
        assertLt(s_mockTokenTest.balanceOf(USER1), ONE_THOUSAND_MT);
    }

    /// @notice Test to ensure share price  remains stable without yield.
    function testSharePriceRemainsStableWithoutYield() public {
        // Call the internal `depositAsUser1` helper function.
        _depositAsUser1();
        // Call the internal `depositAsUser2` helper function.
        _depositAsUser2();

        // Calculate assets per shares.
        uint256 assetsPerShares = s_vaultCore.totalAssets() * 1e18 / s_vaultCore.s_totalShares();

        // Assert assert per shares is equal 1e18.
        assertEq(assetsPerShares, 1e18);
    }

    /// @notice Test to ensure zero shares can't be converted to asset.
    function testConvertToAssets_RevertsZeroSharesInput() public {
        // Revert since zero shares can't be converted to asset.
        vm.expectRevert(Utils.ZeroSharesInput.selector);
        vm.prank(USER2);
        s_vaultCore.convertToAssets(0);
    }

    /// @notice Test to ensure shares can't be converted when there's zero shares balance.
    function testConvertToAssets_RevertsZeroTotalShares() public {
        // Revert since shares can't be converted when there's zero shares balance.
        vm.expectRevert(Utils.ZeroTotalShares.selector);
        vm.prank(USER1);
        s_vaultCore.convertToAssets(ONE_THOUSAND_SHARES);
    }

    /// @notice Test to ensure users can claim back ETH mistakenly sent to the contract.
    function testClaimMistakenETH_Succeeds() public {
        // Assert the contract received ETH user3 sent during setup.
        assertEq(address(s_vaultCore).balance, ETH_AMOUNT);

        // Assert user3's mistaken ETH balance on the contract is equal one ETH.
        assertEq(s_vaultCore.userMistakenETHBalance(USER3), ETH_AMOUNT);

        // Prank as user3 and claim back ETH.
        vm.prank(USER3);
        s_vaultCore.claimMistakenETH();

        // Assert user3's mistaken ETH balance on the contract is now equal to zero.
        assertEq(s_vaultCore.userMistakenETHBalance(USER3), 0);
    }

    // ============================================ Unit Test: Public Read Function ========================================
    /// @notice Test to ensure total assets returns the vault balance and the deployed strategy's balance.
    function testTotalAssets_Returns() public {
        // Call the internal `_setActiveStrategy` helper function.
        _setActiveStrategy();

        // Call the internal `_assignManagerAndDeposit` helper function.
        _assignManagerAndDeposit();

        // Assert the vault and strategy's total assets is equal 2000 MT tokens.
        assertEq(s_vaultCore.totalAssets(), ONE_THOUSAND_MT * 2);
    }
}
