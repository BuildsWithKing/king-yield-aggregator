// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

/// @title AaveStrategyMockTest - Test contract for AaveStrategyMock.
/// @author Michealking (@BuildsWithKing).
/// @notice Created on the 19th of Dec, 2025.

import {BaseTest} from ".././BaseTest.t.sol";
import {StrategyTypes} from "../../src/types/StrategyTypes.sol";
import {AaveStrategyMock} from "../../src/mocks/AaveStrategyMock.sol";
import {Utils} from "../../src/Utils.sol";

contract AaveStrategyMockTest is BaseTest {
    // =========================================== Unit Test: Constructor ================================================
    /// @notice Test to ensure constructor sets the king, asset's address, aprScaled and strategy name at deployment.
    function testConstructor_Succeeds() public view {
        // Assert the contract king is equal to KING.
        assertEq(s_aaveStrategyMock.s_king(), KING);

        // Assert the contract's asset is equal to mock token.
        assertEq(address(s_aaveStrategyMock.s_asset()), address(s_mockTokenTest));

        // Assert the contract's current APR is equal to 10e16.
        assertEq(s_aaveStrategyMock.currentAPR(), 10e16);

        // Assert the strategy's name is aave.
        assertEq(s_aaveStrategyMock.name(), "AAVE");
    }

    // ============================================ Unit Test: External Write Functions ====================================
    /// @notice Test to ensure only the strategy manager address can withdraw to an address. 
    function testWithdrawTo_RevertsUnauthorizedAccess() public  {
        // Revert since user2 is an unauthorized caller. 
        vm.expectRevert(abi.encodeWithSelector(Utils.UnauthorizedAccess.selector,USER2));
        vm.prank(USER2);
        s_aaveStrategyMock.withdrawTo(USER2, ONE_THOUSAND_MT);
    }

    // ========================================== Unit Test: King External Write Functions =================================
    /// @notice Test to ensure the king can simulate yield accumulation into the strategy.
    function testAccrue_Succeeds() public {
        // Approve, Accrue and Prank as the king.
        vm.startPrank(KING);
        s_mockTokenTest.approve(address(s_aaveStrategyMock), ONE_THOUSAND_MT);
        s_aaveStrategyMock.accrue(ONE_THOUSAND_MT);
        vm.stopPrank();
    }

    /// @notice Test to ensure only the king can simulate yield accumulation.
    function testAccrue_Reverts() public {
        // Revert since user3 is not the king.
        vm.expectRevert();
        vm.prank(USER3);
        s_aaveStrategyMock.accrue(ONE_THOUSAND_MT);

        // Revert since the admin is not the king.
        vm.expectRevert();
        vm.prank(ADMIN);
        s_aaveStrategyMock.accrue(ONE_THOUSAND_MT);
    }

    /// @notice Test to ensure the king can set APR on the strategy.
    function testSetAPR_Succeeds() public {
        // Assign oneFifty.
        uint256 oneFifty = 150e16;

        // Emit the event APRSet and set APR as the king.
        vm.expectEmit(true, true, true, false);
        emit StrategyTypes.APRSet(KING, oneFifty, oneFifty);
        vm.prank(KING);
        s_aaveStrategyMock.setAPR(oneFifty);

        // Assert the contract's current APR is equal to 150e16.
        assertEq(s_aaveStrategyMock.currentAPR(), oneFifty);
    }

    /// @notice Test to ensure only the king can set APR on the strategy.
    function testSetAPR_Reverts() public {
        // Assign oneFifty.
        uint256 oneFifty = 150e16;

        // Revert since user3 is not the king.
        vm.expectRevert();
        vm.prank(USER3);
        s_aaveStrategyMock.setAPR(oneFifty);

        // Revert since the admin is not the king.
        vm.expectRevert();
        vm.prank(ADMIN);
        s_aaveStrategyMock.setAPR(oneFifty);
    }
}
