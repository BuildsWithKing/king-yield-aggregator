// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

/// @title VaultCoreTest - VaultCoreTest contract for KingYieldAggregator.
/// @author Michealking (@BuildsWithKing).
/// @notice Created on the 10th of Dec, 2025.

/// @notice Imports BaseTest, VaultTypes, and VaultCore contract.
import {BaseTest} from ".././BaseTest.t.sol";
import {VaultTypes} from "../../src/Types/VaultTypes.sol";
import {VaultCore} from "../../src/VaultCore.sol";
import {KingClaimMistakenETH} from "buildswithking-security/access/guards/KingClaimMistakenETH.sol";
import {Utils} from "../../src/Utils.sol";

contract VaultCoreTest is BaseTest {
    // =========================================== Unit Test: Constructor ================================================
    /// @notice Test to ensure constructor sets the king, admin and asset address at deployment.
    function testConstructor_Succeeds() public view {
        // Assert the contract king is equal to KING.
        assertEq(s_vaultCore.s_king(), KING);

        // Assert the contract's admin is equal to ADMIN.
        assertEq(s_vaultCore.s_vaultAdmin(), ADMIN);

        // Assert the contract's asset is equal to mockToken.
        assertEq(address(s_vaultCore.s_asset()), address(s_mockTokenTest));
    }
    // =========================================== Unit Test: King External Write Function ============================
    /// @notice Test to ensure the king can assign a new admin.

    function testAssignAdmin_Succeeds() public {
        // Prank and assign a new admin as the king.
        vm.prank(KING);
        s_vaultCore.assignAdmin(NEWADMIN);

        // Assert the old admin is no longer the admin.
        assert(s_vaultCore.s_vaultAdmin() != ADMIN);

        // Assert the contract's admin is equal to NEWADMIN.
        assertEq(s_vaultCore.s_vaultAdmin(), NEWADMIN);
    }

    /// @notice Test to ensure only the king can assign a new admin.
    function testAssignAdmin_Reverts() public {
        // Revert since ADMIN isn't the king.
        vm.expectRevert();
        vm.prank(ADMIN);
        s_vaultCore.assignAdmin(USER3);
    }
    // =========================================== Unit Test: King and Admin's External Write Functions ===============
    /// @notice Test to ensure the king and the admin can assign a strategy manager.

    function testAssignStrategyManager_Succeeds() public {
        // Prank and assign strategy manager as the admin.
        vm.prank(ADMIN);
        s_vaultCore.assignStrategyManager(address(s_strategyManager));

        // Assert the contract strategy manager is equal to strategyManager.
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
     * @notice Test to ensure the king and the admin can't change the strategy manager's address
     *             while it still has deployed funds.
     */
    function testAssignStrategyManager_RevertsMustWithdrawBeforeChange() public {
        // Prank and deposit funds to the vault as user1.
        vm.prank(USER1);
        s_vaultCore.deposit(ONE_THOUSAND_MT);

        // Revert since the old strategy manager still has deposited funds on the aave strategy.
        vm.expectRevert(
            abi.encodeWithSelector(Utils.MustWithdrawBeforeChange.selector, s_aaveStrategyMock.totalAssets())
        );
        vm.prank(ADMIN);
        s_vaultCore.assignStrategyManager(address(s_dummyContract));
    }
    // =========================================== Unit Test: External Write Functions ================================
}
