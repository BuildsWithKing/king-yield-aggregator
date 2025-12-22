// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

/// @title RebalancerTest - Test contract for Rebalancer.
/// @author Michealking (@BuildsWithKing).
/// @notice Created on the 18th of Dec, 2025.

/// @notice Imports BaseTest, Rebalancer, ManagerTypes and Utility contracts.
import {BaseTest} from ".././BaseTest.t.sol";
import {Rebalancer} from "../../src/Rebalancer.sol";
import {ManagerTypes} from "../../src/types/ManagerTypes.sol";
import {Utils} from "../../src/Utils.sol";
import {StrategyManager} from "../../src/StrategyManager.sol";

contract RebalancerHarness is Rebalancer {
    /// @notice Sets the king, admin, and manager address at deployment.
    /// @param _king The king's address.
    /// @param _admin The admin's address.
    /// @param _manager The strategy manager's contract address.
    constructor(address _king, address _admin, address _manager) Rebalancer(_king, _admin, _manager) {}

    // ============================================= External Read Function ===============================
    /// @notice Exposes selectBestStrategy internal helper function.
    /// @return bestId The identification number of the strategy with the highest APR.
    function exposedSelectBestStrategy() external view returns (uint256) {
        return _selectBestStrategy();
    }
}

contract RebalancerTest is BaseTest {
    // =========================================== Unit Test: Constructor ================================================
    /// @notice Test to ensure constructor sets the king, admin, and strategy manager's address at deployment.
    function testConstructor_Succeeds() public view {
        // Assert the contract king is equal to KING.
        assertEq(s_rebalancer.s_king(), KING);

        // Assert the contract's admin is equal to ADMIN.
        assertEq(s_rebalancer.s_rebalancerAdmin(), ADMIN);

        // Assert the contract's manager is the strategy manager's address.
        assertEq(address(s_rebalancer.i_manager()), address(s_strategyManager));
    }

    // ====================== Unit Test: Internal Helper Function ===============================
    /// @notice Test to ensure there must not be zero strategies on the strategy manager.
    function testSelectBestStrategy_RevertsZeroStrategies() public {
        // Assign rebalancerHarness
        RebalancerHarness rebalancerHarness;

        // Assign newManager.
        StrategyManager newManager;

        // Prank as the king and create a new instance of StrategyManager and RebalancerHarness contract.
        vm.startPrank(KING);
        newManager = new StrategyManager(KING, ADMIN, address(s_mockTokenTest), address(s_vaultCore));
        rebalancerHarness = new RebalancerHarness(KING, ADMIN, address(newManager));
        vm.stopPrank();

        vm.prank(ADMIN);
        s_strategyManager.addRebalancer(address(rebalancerHarness));

        // Revert since there's no strategy.
        vm.expectRevert(Utils.ZeroStrategies.selector);
        vm.prank(ADMIN);
        rebalancerHarness.exposedSelectBestStrategy();
    }

    // ====================== Unit Test: King External Write Function ============================
    /// @notice Test to ensure the king can assign a new admin.
    function testAssignAdmin_Succeeds() public {
        // Prank and assign a new admin as the king.
        vm.prank(KING);
        s_rebalancer.assignAdmin(NEWADMIN);

        // Assert the old admin is no longer the admin.
        assert(s_rebalancer.s_rebalancerAdmin() != ADMIN);

        // Assert the contract's admin is equal to NEWADMIN.
        assertEq(s_rebalancer.s_rebalancerAdmin(), NEWADMIN);
    }

    /// @notice Test to ensure only the king can assign a new admin.
    function testAssignAdmin_Reverts() public {
        // Revert since ADMIN isn't the king.
        vm.expectRevert();
        vm.prank(ADMIN);
        s_rebalancer.assignAdmin(USER3);
    }

    // ======================= Unit Test: King or Admin Write Function ====================================
    /// @notice Test to ensure the king or admin can perform rebalancing.
    function testPerformRebalance_Succeeds() public {
        // Call the internal `_setActiveStrategy` helper function.
        _setActiveStrategy();

        // Call the internal `_assignManagerAndDeposit` helper function.
        _assignManagerAndDeposit();

        // Call the internal `_addRebalancer` helper function.
        _addRebalancer();

        // Call the internal `_postponeTimestamp` helper function.
        _postponeTimestamp();

        // Emit the events and prank as the King.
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
        emit Rebalancer.RebalancePlanned(1, 2);
        emit Rebalancer.Rebalanced(1, 2, block.timestamp, address(s_rebalancer));
        vm.prank(KING);
        s_rebalancer.performRebalance();
    }

    /// @notice Test to ensure the king or admin can rebalance only when there's an active strategy.
    function testPerformRebalance_RevertsNoActiveStrategy() public {
        // Call the internal `_addRebalancer` helper function.
        _addRebalancer();

        // Call the internal `_postponeTimestamp` helper function.
        _postponeTimestamp();

        // Revert since there's no active strategy.
        vm.expectRevert(Utils.NoActiveStrategy.selector);
        vm.prank(ADMIN);
        s_rebalancer.performRebalance();
    }

    /// @notice Test to ensure the king or admin can't perform rebalancing immediately after rebalancing.
    function testPerformRebalance_RevertsCooldownIsActive() public {
        // Call the internal `_addRebalancer` helper function.
        _addRebalancer();

        // Revert since the king just rebalanced the assets.
        vm.expectRevert(Utils.CooldownIsActive.selector);
        vm.prank(ADMIN);
        s_rebalancer.performRebalance();
    }

    /// @notice Test to ensure users can claim back ETH mistakenly sent to the contract.
    function testClaimMistakenETH_Succeeds() public {
        // Assert the contract received ETH user3 sent during setup.
        assertEq(address(s_rebalancer).balance, ETH_AMOUNT);

        // Assert user3's mistaken ETH balance on the contract is equal one ETH.
        assertEq(s_rebalancer.userMistakenETHBalance(USER3), ETH_AMOUNT);

        // Prank as user3 and claim back ETH.
        vm.prank(USER3);
        s_rebalancer.claimMistakenETH();

        // Assert user3's mistaken ETH balance on the contract is now equal to zero.
        assertEq(s_rebalancer.userMistakenETHBalance(USER3), 0);
    }
}
