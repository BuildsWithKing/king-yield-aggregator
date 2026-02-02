// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

/// @title StrategyManagerTest - Test contract for StrategyManager.
/// @author Michealking (@BuildsWithKing).
/// @notice Created on the 16th of Dec, 2025.

/// @notice Imports BaseTest, ManagerTypes, StrategyManager, KingClaimMistakenETH, Utils, BadStrategyMock, and Rebalancer contract.
import {BaseTest} from ".././BaseTest.t.sol";
import {ManagerTypes} from "../../src/types/ManagerTypes.sol";
import {StrategyManager} from "../../src/StrategyManager.sol";
import {KingClaimMistakenETH} from "buildswithking-security/access/guards/KingClaimMistakenETH.sol";
import {Utils} from "../../src/Utils.sol";
import {BadStrategyMock} from ".././BadStrategyMock.t.sol";
import {Rebalancer} from "../../src/Rebalancer.sol";

contract StrategyManagerHarness is StrategyManager {
    // ===================================== Constructor ====================================
    /// @notice Sets the king, admin, asset, and vault's address at deployment.
    /// @param _king The king's address.
    /// @param _admin The strategy manager admin's address.
    /// @param _asset The asset's contract address.
    /// @param _vault The vault's address.
    constructor(address _king, address _admin, address _asset, address _vault)
        StrategyManager(_king, _admin, _asset, _vault)
    {}

    // ===================================== King Write Function =============================
    /// @notice Forces rebalance status to true.
    /// @param status true || false.
    function forceRebalanceStatus(bool status) external onlyKing {
        s_rebalanceStatus = status;
    }
}

contract StrategyManagerTest is BaseTest {
    // =========================================== Unit Test: Constructor ================================================
    /// @notice Test to ensure constructor sets the king, admin, asset and vault's address at deployment.
    function testConstructor_Succeeds() public view {
        // Assert the contract king is equal to KING.
        assertEq(s_strategyManager.s_king(), KING);

        // Assert the contract's admin is equal to ADMIN.
        assertEq(s_strategyManager.s_managerAdmin(), ADMIN);

        // Assert the contract's asset is equal to mockToken.
        assertEq(address(s_strategyManager.s_asset()), address(s_mockTokenTest));

        // Assert the vault's address is equal to valtCore's address.
        assertEq(address(s_strategyManager.i_vault()), address(s_vaultCore));
    }

    // ====================== Unit Test: King External Write Function ============================
    /// @notice Test to ensure the king can assign a new admin.
    function testAssignAdmin_Succeeds() public {
        // Prank and assign a new admin as the king.
        vm.prank(KING);
        s_strategyManager.assignAdmin(NEWADMIN);

        // Assert the old admin is no longer the admin.
        assert(s_strategyManager.s_managerAdmin() != ADMIN);

        // Assert the contract's admin is equal to NEWADMIN.
        assertEq(s_strategyManager.s_managerAdmin(), NEWADMIN);
    }

    /// @notice Test to ensure only the king can assign a new admin.
    function testAssignAdmin_Reverts() public {
        // Revert since ADMIN isn't the king.
        vm.expectRevert();
        vm.prank(ADMIN);
        s_strategyManager.assignAdmin(USER3);
    }

    // ============================= Unit Test: King or Admin's External Write Functions =============
    /// @notice Test to ensure the king or the admin can add existing strategies.
    function testAddStrategy_RevertsStrategyAlreadyExists() public {
        // Call the internal `_setActiveStrategy` helper function.
        _setActiveStrategy();

        // Call the internal `_assignManagerAndDeposit` helper function.
        _assignManagerAndDeposit();

        // Revert since aave strategy already exists.
        vm.expectRevert(abi.encodeWithSelector(Utils.StrategyAlreadyExists.selector, address(s_aaveStrategyMock)));
        vm.prank(ADMIN);
        s_strategyManager.addStrategy(address(s_aaveStrategyMock));
    }

    /// @notice Test to ensure the king or the admin can't add EOA as strategy.
    function testAddStrategy_RevertsInvalidAddress() public {
        // Revert since EOA can't be assigned as strategy.
        vm.expectRevert(abi.encodeWithSelector(KingClaimMistakenETH.InvalidAddress.selector, USER3));
        vm.prank(KING);
        s_strategyManager.addStrategy(USER3);
    }

    /// @notice Test to ensure the king or the admin can remove strategies.
    function testRemoveStrategy_Succeeds() public {
        // Emit the event StrategyRemoved, prank and remove strategy as the admin.
        vm.expectEmit(true, true, false, false);
        emit ManagerTypes.StrategyRemoved(2, address(s_compoundStrategyMock));
        vm.prank(ADMIN);
        s_strategyManager.removeStrategy(address(s_compoundStrategyMock));

        // Assert there's no strategy with the id (2).
        assertEq(address(s_strategyManager.s_strategies(2)), ZERO);
    }

    /// @notice Test to ensure the king or the admin can't remove strategies with deposited funds unless withdrawn.
    function testRemoveStrategy_RevertsMustWithdrawBeforeRemoval() public {
        // Call the internal `_setActiveStrategy` helper function.
        _setActiveStrategy();

        // Call the internal `_assignManagerAndDeposit` helper function.
        _assignManagerAndDeposit();

        // Revert since aave strategy has deposited funds.
        vm.expectRevert(
            abi.encodeWithSelector(
                Utils.MustWithdrawBeforeRemoval.selector, address(s_aaveStrategyMock), ONE_THOUSAND_MT * 2
            )
        );
        vm.prank(KING);
        s_strategyManager.removeStrategy(address(s_aaveStrategyMock));
    }

    /// @notice Test to ensure the king or the admin can't remove a non-existing strategy.
    function testRemoveStrategy_RevertsStrategyNotFound() public {
        // Revert since strategy doesn't existing.
        vm.expectRevert(abi.encodeWithSelector(Utils.StrategyNotFound.selector, address(s_dummyContract)));
        vm.prank(ADMIN);
        s_strategyManager.removeStrategy(address(s_dummyContract));
    }

    /// @notice Test to ensure the king or the admin can't remove EOA as strategy.
    function testRemoveStrategy_RevertsInvalidAddress() public {
        // Revert since EOA can't be removed as strategy.
        vm.expectRevert(abi.encodeWithSelector(KingClaimMistakenETH.InvalidAddress.selector, USER2));
        vm.prank(KING);
        s_strategyManager.removeStrategy(USER2);
    }

    /// @notice Test to ensure the king or admin can remove strategies with deposited funds after withdrawal.
    function testRemoveStrategy_SucceedsForActiveStrategy_AfterWithdrawal() public {
        // Call the internal `_setActiveStrategy` helper function.
        _setActiveStrategy();

        // Call the internal `_assignManagerAndDeposit` helper function.
        _assignManagerAndDeposit();

        // Prank and withdraw all as the vault's address.
        vm.prank(address(s_vaultCore));
        s_strategyManager.emergencyWithdrawAll();

        // Emit the event StrategyRemoved, prank and remove strategy as the admin.
        vm.expectEmit(true, true, false, false);
        emit ManagerTypes.StrategyRemoved(1, address(s_aaveStrategyMock));
        vm.prank(ADMIN);
        s_strategyManager.removeStrategy(address(s_aaveStrategyMock));

        // Assert there's no strategy with the id (1).
        assertEq(address(s_strategyManager.s_strategies(1)), ZERO);
    }

    /// @notice Test to ensure the king or admin can't set zero or non-existing Id as active.
    function testSetActiveStrategy_RevertsInvalidId() public {
        // Revert since 0 is not an existing Id.
        vm.expectRevert(abi.encodeWithSelector(Utils.InvalidId.selector, 0));
        vm.prank(KING);
        s_strategyManager.setActiveStrategy(0);

        // Revert since 5 is not an existing Id.
        vm.expectRevert(abi.encodeWithSelector(Utils.InvalidId.selector, 5));
        vm.prank(KING);
        s_strategyManager.setActiveStrategy(5);
    }

    /// @notice Test to ensure the king or admin can't set an already deleted strategy as the active strategy.
    function testSetActiveStrategy_RevertsStrategyNotFound() public {
        // Prank and remove compound strategy mock as the admin.
        vm.prank(ADMIN);
        s_strategyManager.removeStrategy(address(s_compoundStrategyMock));

        vm.expectRevert(abi.encodeWithSelector(Utils.StrategyNotFound.selector, ZERO));
        vm.prank(ADMIN);
        s_strategyManager.setActiveStrategy(2);
    }

    /// @notice Test to ensure the king or admin can't set an already active strategy as active.
    function testSetActiveStrategy_Exits() public {
        // Call the internal `_setActiveStrategy` helper function.
        _setActiveStrategy();

        // Exit since the strategy is already active.
        vm.prank(KING);
        s_strategyManager.setActiveStrategy(1);
    }

    /// @notice Test to ensure the king or the admin can set reblancer.
    function testAddRebalancer_Succeeds() public {
        // Call the internal `_addRebalancer` helper function.
        _addRebalancer();

        // Assert contract rebalancer's address is equal to s_rebalancer.
        assertEq(s_strategyManager.s_rebalancer(), address(s_rebalancer));
    }

    /// @notice Test to ensure only the king or the admin can set rebalancer.
    function testAddRebalancer_Reverts() public {
        // Revert since USER3 isn't the admin or the king.
        vm.expectRevert();
        vm.prank(USER3);
        s_strategyManager.addRebalancer(address(s_rebalancer));
    }

    /// @notice Test to ensure the rebalancer's address can't be EOA.
    function testAddRebalancer_RevertsInvalidAddress() public {
        // Revert since rebalncer's address can't be EOA.
        vm.expectRevert(abi.encodeWithSelector(KingClaimMistakenETH.InvalidAddress.selector, USER3));
        vm.prank(KING);
        s_strategyManager.addRebalancer(USER3);
    }

    /// @notice Test to ensure the rebalancer's address can't be changed when it's active.
    function testAddRebalancer_RevertsActiveRebalancer() public {
        // Assign s_strategyManagerHarness.
        StrategyManagerHarness s_strategyManagerHarness;

        // Prank, deploy contract and force rebalance status as the king.
        vm.startPrank(KING);
        s_strategyManagerHarness =
            new StrategyManagerHarness(KING, ADMIN, address(s_mockTokenTest), address(s_vaultCore));

        // Force rebalance and set status to true.
        s_strategyManagerHarness.forceRebalanceStatus(true);

        // Stop pranking as the king.
        vm.stopPrank();

        // Revert since the rebalance status is true.
        vm.expectRevert(Utils.ActiveRebalancer.selector);
        vm.prank(ADMIN);
        s_strategyManagerHarness.addRebalancer(address(s_dummyContract));
    }

    // ====================================== Unit Test: Vault's External Write Functions =======================
    /// @notice Test to ensure only vaultCore address can call the `depositToActive` function.
    function testDepositToActive_RevertsUnauthorizedAccess() public {
        // Revert since the rebalancer's address is not the vault core's address.
        vm.expectRevert(abi.encodeWithSelector(Utils.UnauthorizedAccess.selector, address(s_rebalancer)));
        vm.prank(address(s_rebalancer));
        s_strategyManager.depositToActive(ONE_THOUSAND_MT);
    }

    /// @notice Test to ensure the vault address can only withdraw when there's an active strategy.
    function testWithdrawFromActive_RevertsNoActiveStrategy() public {
        // Revert since there's no active strategy.
        vm.expectRevert(Utils.NoActiveStrategy.selector);
        vm.prank(address(s_vaultCore));
        s_strategyManager.withdrawFromActive(ONE_THOUSAND_MT);
    }

    /// @notice Test to ensure strategy manager reverts insufficient withdrawal for bad strategies.
    function testWithdrawFromActive_RevertsInsufficientWithdrawal() public {
        // Assign bad.
        BadStrategyMock bad;

        // Create a new instance of BadStrategyMock.
        bad = new BadStrategyMock(s_mockTokenTest);

        // Add strategy and set active strategy as the admin.
        vm.startPrank(ADMIN);
        s_strategyManager.addStrategy(address(bad));
        s_strategyManager.setActiveStrategy(3);
        vm.stopPrank();

        // Call the internal `_assignManagerAndDeposit` helper function.
        _assignManagerAndDeposit();

        // Assert bad strategy's balance is equal to 2000 MT.
        assertEq(bad.totalAssets(), ONE_THOUSAND_MT * 2);

        // Assert vaultCore balance is equal zero.
        assertEq(s_mockTokenTest.balanceOf(address(s_vaultCore)), 0);

        // Revert since the bad strategy returns 500 Mt token rather than 1000 MT token.
        vm.expectRevert(abi.encodeWithSelector(Utils.InsufficientWithdrawal.selector, FIVE_HUNDRED_MT, ONE_THOUSAND_MT));
        vm.prank(address(s_vaultCore));
        s_strategyManager.withdrawFromActive(ONE_THOUSAND_MT);

        // Assign oneHundred.
        uint256 oneHundred = 100e16;

        // Withdraw all funds to the king's address.
        bad.withdrawAllTo(KING);

        // Assert bad strategy's asset address is equal mock token's address.
        assertEq(address(bad.s_asset()), address(s_mockTokenTest));

        // Assert bad strategy's current APR is equal 100e16.
        assertEq(bad.currentAPR(), oneHundred);

        // Assert bad strategy's name is equal "BadStrategyMock".
        assertEq(bad.name(), "BadStrategyMock");
    }

    /// @notice Test to ensure only vaultCore address can call the `withdrawFromActive` function.
    function testWithdrawFromActive_RevertsUnauthorizedAccess() public {
        // Revert since the strategy manager's address is not the vault core's address.
        vm.expectRevert(abi.encodeWithSelector(Utils.UnauthorizedAccess.selector, address(s_strategyManager)));
        vm.prank(address(s_strategyManager));
        s_strategyManager.withdrawFromActive(ONE_THOUSAND_MT);
    }

    /// @notice Test to ensure the vault can withdraw all its balance from the active strategy.
    function testWithdrawAll_Succeeds() public {
        // Call the internal `_setActiveStrategy` helper function.
        _setActiveStrategy();

        // Call the internal `_assignManagerAndDeposit` helper function.
        _assignManagerAndDeposit();

        //Emit event WithdrawnFromStrategy, Prank and withdraw all as the vault's address.
        vm.expectEmit(true, true, true, true);
        emit ManagerTypes.WithdrawnFromStrategy(
            s_strategyManager.activeStrategyId(), address(s_aaveStrategyMock), ONE_THOUSAND_MT * 2, address(s_vaultCore)
        );
        vm.prank(address(s_vaultCore));
        s_strategyManager.emergencyWithdrawAll();

        // Assert the vault's token balance is equal to 2000.
        assertEq(s_mockTokenTest.balanceOf(address(s_vaultCore)), ONE_THOUSAND_MT * 2);

        // Assert the strategy's token balance is equal to zero.
        assertEq(s_mockTokenTest.balanceOf(address(s_aaveStrategyMock)), 0);
    }

    /// @notice Test to ensure only the vault's address can withdraw all.
    function testWithdrawAll_RevertsUnauthorizedAccess() public {
        // Revert since user3's address isn't the vault's address.
        vm.expectRevert(abi.encodeWithSelector(Utils.UnauthorizedAccess.selector, USER3));
        vm.prank(USER3);
        s_strategyManager.emergencyWithdrawAll();
    }

    /// @notice Test to ensure emergencyWithdrawAll reverts Insufficient withdrawal.
    function testWithdrawAll_RevertsInsufficientWithdrawal() public {
        // Revert since the vault's balance on the strategy is equal to zero.
        vm.expectRevert(abi.encodeWithSelector(Utils.InsufficientWithdrawal.selector, 0, 0));
        vm.prank(address(s_vaultCore));
        s_strategyManager.emergencyWithdrawAll();
    }

    // ====================================== Unit Test: Rebalancer Write Function ============================
    /// @notice Test to ensure the rebalancer can rebalance from a strategy with low APR to a strategy with a higher APR.
    function testRebalanceFromTo_Succeeds() public {
        // Call the internal `_setActiveStrategy` helper function.
        _setActiveStrategy();

        // Call the internal `_assignManagerAndDeposit` helper function.
        _assignManagerAndDeposit();

        // Call the internal `_addRebalancer` helper function.
        _addRebalancer();

        // Emit the events and prank and the rebalancer.
        vm.expectEmit(true, true, true, true);
        emit ManagerTypes.WithdrawnFromStrategy(
            s_strategyManager.activeStrategyId(),
            address(s_aaveStrategyMock),
            ONE_THOUSAND_MT * 2,
            address(s_strategyManager)
        );
        emit ManagerTypes.DepositedToStrategy(
            2, address(s_compoundStrategyMock), ONE_THOUSAND_MT * 2, address(s_strategyManager)
        );

        emit ManagerTypes.ActiveStrategyChanged(1, 2);
        emit Rebalancer.Rebalanced(1, 2, block.timestamp, address(s_rebalancer));
        vm.prank(address(s_rebalancer));
        s_strategyManager.rebalanceFromTo(1, 2);

        // Assert 2 is now the active strategy.
        assertEq(s_strategyManager.activeStrategyId(), 2);

        // Call the internal `_postponeTimestamp` helper function.
        _postponeTimestamp();

        // Assign twoFifty.
        uint256 twoFifty = 250;

        // Prank and set APR as the king.
        vm.prank(KING);
        s_aaveStrategyMock.setAPR(twoFifty);

        // Prank and rebalance asset as the rebalancer's address.
        vm.prank(address(s_rebalancer));
        s_strategyManager.rebalanceFromTo(2, 1);

        // Assert 1 is now the active strategy.
        assertEq(s_strategyManager.activeStrategyId(), 1);
    }

    /// @notice Test to ensure only the rebalancer's address can call `rebalanceFromTo`.
    function testRebalanceFromTo_RevertsUnauthorizedAccess() public {
        // Call the internal `_addRebalancer` helper function.
        _addRebalancer();

        // Revert since the king's address is not the rebalancer's address.
        vm.expectRevert(abi.encodeWithSelector(Utils.UnauthorizedAccess.selector, KING));
        vm.prank(KING);
        s_strategyManager.rebalanceFromTo(1, 2);

        // Revert since the admin's address is not the rebalancer's address.
        vm.expectRevert(abi.encodeWithSelector(Utils.UnauthorizedAccess.selector, ADMIN));
        vm.prank(ADMIN);
        s_strategyManager.rebalanceFromTo(1, 2);

        // Revert since the vault's address is not the rebalancer's address.
        vm.expectRevert(abi.encodeWithSelector(Utils.UnauthorizedAccess.selector, address(s_vaultCore)));
        vm.prank(address(s_vaultCore));
        s_strategyManager.rebalanceFromTo(1, 2);

        // Revert since the strategy manager's address is not the rebalancer's address.
        vm.expectRevert(abi.encodeWithSelector(Utils.UnauthorizedAccess.selector, address(s_strategyManager)));
        vm.prank(address(s_strategyManager));
        s_strategyManager.rebalanceFromTo(1, 2);
    }

    /// @notice Test to ensure fromId and toId can't be zero or a non-existing strategy id.
    function testRebalanceFromTo_RevertsInvalidId() public {
        // Call the internal `_addRebalancer` helper function.
        _addRebalancer();

        // Revert since fromId can't be zero.
        vm.expectRevert(abi.encodeWithSelector(Utils.InvalidId.selector, 0));
        vm.prank(address(s_rebalancer));
        s_strategyManager.rebalanceFromTo(0, 2);

        // Revert since toId can't be zero.
        vm.expectRevert(abi.encodeWithSelector(Utils.InvalidId.selector, 0));
        vm.prank(address(s_rebalancer));
        s_strategyManager.rebalanceFromTo(1, 0);

        // Revert since fromId must be an existing Id.
        vm.expectRevert(abi.encodeWithSelector(Utils.InvalidId.selector, 5));
        vm.prank(address(s_rebalancer));
        s_strategyManager.rebalanceFromTo(5, 2);

        // Revert since toId must be an existing Id.
        vm.expectRevert(abi.encodeWithSelector(Utils.InvalidId.selector, 5));
        vm.prank(address(s_rebalancer));
        s_strategyManager.rebalanceFromTo(1, 5);
    }

    /// @notice Test to ensure fromId and toId can't be the same.
    function testRebalanceFromTo_RevertsSameStrategy() public {
        // Call the internal `_addRebalancer` helper function.
        _addRebalancer();

        // Revert since fromId and toId must be different id's.
        vm.expectRevert(Utils.SameStrategy.selector);
        vm.prank(address(s_rebalancer));
        s_strategyManager.rebalanceFromTo(1, 1);
    }

    /// @notice Test to ensure the fromId or toId can't be a deleted strategy.
    function testRebalanceFromTo_RevertsStrategyNotFound() public {
        // Prank and remove compound strategy mock as the admin.
        vm.prank(ADMIN);
        s_strategyManager.removeStrategy(address(s_compoundStrategyMock));

        // Call the internal `_addRebalancer` helper function.
        _addRebalancer();

        // Revert since compound strategy has been deleted.
        vm.expectRevert(abi.encodeWithSelector(Utils.StrategyNotFound.selector, ZERO));
        vm.prank(address(s_rebalancer));
        s_strategyManager.rebalanceFromTo(1, 2);
    }

    /// @notice Test to ensure rebalancing works only when fromId has deposited funds to transfer to the toId.
    function testRebalanceFromTo_RevertsNothingToRebalance() public {
        // Call the internal `_addRebalancer` helper function.
        _addRebalancer();

        // Revert since the fromId has no deposited funds to transfer to the toId.
        vm.expectRevert(Utils.NothingToRebalance.selector);
        vm.prank(address(s_rebalancer));
        s_strategyManager.rebalanceFromTo(1, 2);
    }

    /// @notice Test to ensure users can claim back ETH mistakenly sent to the contract.
    function testClaimMistakenETH_Succeeds() public {
        // Assert the contract received ETH user3 sent during setup.
        assertEq(address(s_strategyManager).balance, ETH_AMOUNT);

        // Assert user3's mistaken ETH balance on the contract is equal one ETH.
        assertEq(s_strategyManager.userMistakenETHBalance(USER3), ETH_AMOUNT);

        // Prank as user3 and claim back ETH.
        vm.prank(USER3);
        s_strategyManager.claimMistakenETH();

        // Assert user3's mistaken ETH balance on the contract is now equal to zero.
        assertEq(s_strategyManager.userMistakenETHBalance(USER3), 0);
    }

    // ================================== Unit Test: External Read Functions ================================
    /// @notice Test to ensure users can view total deployed assets on strategies.
    function testTotalDeployed_Returns() public {
        // Call the internal `_setActiveStrategy` helper function.
        _setActiveStrategy();

        // Call the internal `_assignManagerAndDeposit` helper function.
        _assignManagerAndDeposit();

        // Prank as user 2 and return all total deployed assets.
        vm.prank(USER2);
        uint256 totalDeployed = s_strategyManager.totalDeployed();

        // Assert all strategies total asset is equal to 2000 MT.
        assertEq(totalDeployed, ONE_THOUSAND_MT * 2);
    }

    /// @notice Test to ensure users can view the active strategy's address.
    function testActiveStrategy_Returns() public {
        // Call the internal `_setActiveStrategy` helper function.
        _setActiveStrategy();

        // Prank as user1 and read the active strategy's address.
        vm.prank(USER1);
        address activeStrategy = s_strategyManager.activeStrategy();

        // Assert the active strategy's address is the aave strategy's address.
        assertEq(activeStrategy, address(s_aaveStrategyMock));
    }

    /// @notice Test to ensure users can view the active strategy's id.
    function testActiveStrategyId_Returns() public {
        // Call the internal `_setActiveStrategy` helper function.
        _setActiveStrategy();

        // Prank as user3 and read the active strategy's id.
        vm.prank(USER3);
        uint256 activeStrategyId = s_strategyManager.activeStrategyId();

        // Assert the active strategy's Id is the aave strategy's id (1).
        assertEq(activeStrategyId, 1);
    }

    /// @notice Test to ensure users can view strategies APRs.
    function testStrategyAPRs_Returns() public view {
        // Read the strategies APRs.
        uint256[] memory aprs = s_strategyManager.strategyAPRs();

        // Assert the aprs of the first strategy (aave) is 10e16.
        assertEq(aprs[0], 10e16);

        // Assert the aprs of the second strategy (compound) is 20e16.
        assertEq(aprs[1], 20e16);
    }
}
