// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

/// @title CompoundStrategyMockTest - Test contract for CompoundStrategyMock.
/// @author Michealking (@BuildsWithKing).
/// @notice Created on the 19th of Dec, 2025.

import {BaseTest} from ".././BaseTest.t.sol";
import {StrategyTypes} from "../../src/types/StrategyTypes.sol";
import {CompoundStrategyMock} from "../../src/mocks/CompoundStrategyMock.sol";
import {Utils} from "../../src/Utils.sol";

contract CompoundStrategyMockTest is BaseTest {
    // =========================================== Unit Test: Constructor ================================================
    /// @notice Test to ensure constructor sets the king, asset's address, aprScaled and strategy name at deployment.
    function testConstructor_Succeeds() public view {
        // Assert the contract king is equal to KING.
        assertEq(s_compoundStrategyMock.s_king(), KING);

        // Assert the contract's asset is equal to mock token.
        assertEq(address(s_compoundStrategyMock.s_asset()), address(s_mockTokenTest));

        // Assert the contract's current APR is equal to 20e16.
        assertEq(s_compoundStrategyMock.currentAPR(), 20e16);

        // Assert the strategy's name is compound.
        assertEq(s_compoundStrategyMock.name(), "COMPOUND");
    }

    // ============================================ Unit Test: External Write Functions ====================================
    /// @notice Test to ensure only the strategy manager address can deposit. 
    function testDeposit_RevertsUnauthorizedAccess() public  {
        // Approve asset as user2. 
        vm.prank(USER2);
        s_mockTokenTest.approve(address(s_compoundStrategyMock), ONE_THOUSAND_MT);

        // Revert since user2 is an unauthorized depositor
        vm.expectRevert(abi.encodeWithSelector(Utils.UnauthorizedAccess.selector,USER2));
        vm.prank(USER2);
        s_compoundStrategyMock.deposit(ONE_THOUSAND_MT);
    }

    /// @notice Test to ensure only the strategy manager address can withdraw to an address. 
    function testWithdrawTo_RevertsUnauthorizedAccess() public  {
        // Revert since user2 is an unauthorized caller. 
        vm.expectRevert(abi.encodeWithSelector(Utils.UnauthorizedAccess.selector,USER2));
        vm.prank(USER2);
        s_compoundStrategyMock.withdrawTo(USER2, ONE_THOUSAND_MT);
    }

    // ========================================== Unit Test: King External Write Functions =================================
    /// @notice Test to ensure the king can simulate yield accumulation into the strategy.
    function testAccrue_Succeeds() public {
        // Approve, Accrue and Prank as the king.
        vm.startPrank(KING);
        s_mockTokenTest.approve(address(s_compoundStrategyMock), ONE_THOUSAND_MT);
        s_compoundStrategyMock.accrue(ONE_THOUSAND_MT);
        vm.stopPrank();
    }

    /// @notice Test to ensure only the king can simulate yield accumulation.
    function testAccrue_Reverts() public {
        // Revert since user3 is not the king.
        vm.expectRevert();
        vm.prank(USER3);
        s_compoundStrategyMock.accrue(ONE_THOUSAND_MT);

        // Revert since the admin is not the king.
        vm.expectRevert();
        vm.prank(ADMIN);
        s_compoundStrategyMock.accrue(ONE_THOUSAND_MT);
    }

    /// @notice Test to ensure the king can set APR on the strategy.
    function testSetAPR_Succeeds() public {
        // Assign twoFifty.
        uint256 twoFifty = 250e16;

        // Emit the event APRSet and set APR as the king.
        vm.expectEmit(true, true, true, false);
        emit StrategyTypes.APRSet(KING, 20e16, twoFifty);
        vm.prank(KING);
        s_compoundStrategyMock.setAPR(twoFifty);

        // Assert the contract's current APR is equal to 250e16.
        assertEq(s_compoundStrategyMock.currentAPR(), twoFifty);
    }

    /// @notice Test to ensure only the king can set APR on the strategy.
    function testSetAPR_Reverts() public {
        // Assign twoFifty.
        uint256 twoFifty = 250e16;

        // Revert since user3 is not the king.
        vm.expectRevert();
        vm.prank(USER3);
        s_compoundStrategyMock.setAPR(twoFifty);

        // Revert since the admin is not the king.
        vm.expectRevert();
        vm.prank(ADMIN);
        s_compoundStrategyMock.setAPR(twoFifty);
    }
}
