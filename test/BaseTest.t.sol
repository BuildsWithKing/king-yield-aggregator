// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

/// @title BaseTest - BaseTest contract for KingYieldAggregator.
/// @author Michealking (@BuildsWithKing).
/// @notice Created on the 10th of Dec, 2025.

/**
 * @notice Imports Test from forge standard library, KingYieldAggregatorUSD, DummyContract, Types, Utils, VaultCore,
 *             StrategyManager, Rebalancer, AaveStrategyMock, CompoundStrategyMock contract and IERC20 interface.
 */
import {Test} from "forge-std/Test.sol";
import {KingYieldAggregatorUSD} from "../src/KingYieldAggregatorUSD.sol";
import {DummyContract} from "./DummyContract.t.sol";
import {ManagerTypes} from "../src/types/ManagerTypes.sol";
import {StrategyTypes} from "../src/types/StrategyTypes.sol";
import {VaultTypes} from "../src/types/VaultTypes.sol";
import {Utils} from "../src/Utils.sol";
import {VaultCore} from "../src/VaultCore.sol";
import {StrategyManager} from "../src/StrategyManager.sol";
import {Rebalancer} from "../src/Rebalancer.sol";
import {AaveStrategyMock} from "../src/mocks/AaveStrategyMock.sol";
import {CompoundStrategyMock} from "../src/mocks/CompoundStrategyMock.sol";
import {IERC20} from "buildswithking-security/tokens/ERC20/interfaces/IERC20.sol";

contract BaseTest is Test {
    // -------------------------------------------------- State Variables ----------------------------------
    /// @notice Records mock token test contract address.
    KingYieldAggregatorUSD public s_mockTokenTest;

    /// @notice Records dummy contract address.
    DummyContract public s_dummyContract;

    /// @notice Records vault core's contract address.
    VaultCore public s_vaultCore;

    /// @notice Records strategy manager's contract address.
    StrategyManager public s_strategyManager;

    /// @notice Records the rebalancer's contract address.
    Rebalancer public s_rebalancer;

    /// @notice Records aave strategy mock contract address.
    AaveStrategyMock public s_aaveStrategyMock;

    /// @notice Records compound strategy mock contract address.
    CompoundStrategyMock public s_compoundStrategyMock;

    /// @notice Assigns KING, ZERO, ADMIN, USER1, USER2 and USER3.
    address internal constant KING = address(0x10);
    address internal constant ZERO = address(0);
    address internal constant ADMIN = address(0x5);
    address internal constant NEWADMIN = address(0x6);
    address internal constant USER1 = address(0x1);
    address internal constant USER2 = address(0x2);
    address internal constant USER3 = address(0x3);

    /**
     * @notice Assigns s_aaveAprScaled, s_compoundAprScaled, TOTAL_SUPPLY, STARTING_BALANCE, ETH_AMOUNT,
     *         MINIMUM_FIRST_DEPOSIT, LESS_THAN_MINIMUM, ONE_THOUSAND_MT, ONE_THOUSAND_SHARES,
     *            FIVE_HUNDRED_MT,FIVE_HUNDRED_SHARES and TEN_THOUSAND_MT.
     */
    uint256 internal s_aaveAprScaled = 10e16;
    uint256 internal s_compoundAprScaled = 20e16;
    uint256 internal constant TOTAL_SUPPLY = 100_000_000e18;
    uint256 internal constant STARTING_BALANCE = 10 ether;
    uint256 internal constant ETH_AMOUNT = 1 ether;
    uint256 internal constant MINIMUM_FIRST_DEPOSIT = 1e18;
    uint256 internal constant MINIMUM_LIQUIDITY = 1e18;
    uint256 internal constant LESS_THAN_MINIMUM = 0.9999e18;
    uint256 internal constant ONE_THOUSAND_MT = 1000e18;
    uint256 internal constant ONE_THOUSAND_SHARES = 1000e18;
    uint256 internal constant FIVE_HUNDRED_MT = 500e18;
    uint256 internal constant FIVE_HUNDRED_SHARES = 500e18;
    uint256 internal constant TEN_THOUSAND_MT = 10000e18;

    // =============================================== Setup Function =============================================
    /// @notice This function runs before every other function.
    function setUp() public {
        // Create a new instance of KingYieldAggregatorUSD.
        s_mockTokenTest = new KingYieldAggregatorUSD(KING, TOTAL_SUPPLY);

        // Create a new instance of DummyContractAddress.
        s_dummyContract = new DummyContract();

        /* Prank as the king and create a new instance of VaultCore, 
        StrategyManager, Rebalancer, AaveStrategyMock, CompoundStrategyMock.
        */
        vm.startPrank(KING);
        s_vaultCore = new VaultCore(KING, ADMIN, address(s_mockTokenTest));
        s_strategyManager = new StrategyManager(KING, ADMIN, address(s_mockTokenTest), address(s_vaultCore));
        s_rebalancer = new Rebalancer(KING, ADMIN, address(s_strategyManager));
        s_aaveStrategyMock = new AaveStrategyMock(address(s_mockTokenTest), s_aaveAprScaled, address(s_strategyManager));
        s_compoundStrategyMock = new CompoundStrategyMock(address(s_mockTokenTest), s_compoundAprScaled, address(s_strategyManager));
        vm.stopPrank();

        // Label KING, ZERO, ADMIN, USER1, USER2 & USER3.
        vm.label(KING, "KING");
        vm.label(ZERO, "ZERO");
        vm.label(ADMIN, "ADMIN");
        vm.label(USER1, "USER1");
        vm.label(USER2, "USER2");
        vm.label(USER3, "USER3");

        // Fund 10 ETH to USER3.
        vm.deal(USER3, STARTING_BALANCE);

        // Prank and Fund 1000 token to USER1, and USER2.
        vm.startPrank(KING);
        s_mockTokenTest.transfer(USER1, ONE_THOUSAND_MT);
        s_mockTokenTest.transfer(USER2, ONE_THOUSAND_MT);

        // Stop pranking as the king.
        vm.stopPrank();

        // Prank as user1 and approve the contract to spend the specific amount on your behalf.
        vm.prank(USER1);
        s_mockTokenTest.approve(address(s_vaultCore), ONE_THOUSAND_MT);

        // Prank as user2 and approve the contract to spend the specific amount on your behalf.
        vm.prank(USER2);
        s_mockTokenTest.approve(address(s_vaultCore), ONE_THOUSAND_MT);

        // Prank as user3 and mistakenly deposit ETH to vaultCore, strategymanager, rebalancer.
        vm.startPrank(USER3);
        (bool success,) = payable(address(s_vaultCore)).call{value: ETH_AMOUNT}("");
        payable(address(s_strategyManager)).call{value: ETH_AMOUNT}("");
        payable(address(s_rebalancer)).call{value: ETH_AMOUNT}("");
        assertTrue(success);

        // Stop pranking as user3.
        vm.stopPrank();

        // Emit event StrategyAdded, prank and add strategies as the king.
        vm.expectEmit(true, true, false, false);
        emit ManagerTypes.StrategyAdded(1, address(s_aaveStrategyMock));
        emit ManagerTypes.StrategyAdded(2, address(s_compoundStrategyMock));
        vm.startPrank(KING);
        s_strategyManager.addStrategy(address(s_aaveStrategyMock));
        s_strategyManager.addStrategy(address(s_compoundStrategyMock));
        vm.stopPrank();
    }

    // =============================================== Internal Helper Functions ==================================
    /// @notice Sets an active strategy.
    function _setActiveStrategy() internal {
        // Emit the event ActiveStrategyChanged, prank and set active strategy as the admin.
        vm.expectEmit(true, true, true, false);
        emit ManagerTypes.ActiveStrategyChanged(0, 1);
        vm.prank(ADMIN);
        s_strategyManager.setActiveStrategy(1);
    }

    /// @notice Deposit tokens to the vault as user1.
    function _depositAsUser1() internal {
        // Emit the event Deposited, prank and deposit funds to the vault as user1.
        vm.expectEmit(true, true, true, false);
        emit VaultTypes.Deposited(USER1, ONE_THOUSAND_MT, ONE_THOUSAND_MT - MINIMUM_LIQUIDITY);
        vm.prank(USER1);
        s_vaultCore.deposit(ONE_THOUSAND_MT);
    }

    /// @notice Deposit tokens to the vault as user2.
    function _depositAsUser2() internal {
        // Emit the event Deposited, prank and deposit funds to the vault as user2.
        vm.expectEmit(true, true, true, false);
        emit VaultTypes.Deposited(USER2, ONE_THOUSAND_MT, s_vaultCore.s_shares(USER2));
        vm.prank(USER2);
        s_vaultCore.deposit(ONE_THOUSAND_MT);
    }

    /// @notice Withdraw tokens from the vault as user1.
    function _withdrawAsUser1() internal {
        // Read user1's shares. 
        uint256 shares = s_vaultCore.s_shares(USER1);

        // Assign expectedAssets and convert user1's shares. 
        uint256 expectedAssets = s_vaultCore.convertToAssets(shares);

        // Emit the event Withdrawn, prank and withdraw funds from the vault as user1.
        vm.expectEmit(true, true, true, false);
        emit VaultTypes.Withdrawn(USER1, expectedAssets, shares);
        vm.prank(USER1);
        s_vaultCore.withdraw(shares);
    }

    /// @notice Withdraw tokens from the vault as user2.
    function _withdrawAsUser2() internal {
        // Emit the event Withdrawn, prank and withdraw funds from the vault as user2.
        vm.expectEmit(true, true, true, false);
        emit VaultTypes.Withdrawn(USER2, FIVE_HUNDRED_MT, FIVE_HUNDRED_SHARES);
        vm.prank(USER2);
        s_vaultCore.withdraw(FIVE_HUNDRED_SHARES);
    }

    /// @notice Assigns strategy manager.
    function _assignManager() internal {
        // Emit the event StrategyManagerAssigned, Prank and assign strategy manager as the admin.
        vm.expectEmit(true, true, false, false);
        emit VaultTypes.StrategyManagerAssigned(ZERO, address(s_strategyManager));
        vm.prank(ADMIN);
        s_vaultCore.assignStrategyManager(address(s_strategyManager));
    }

    /// @notice Assign strategy manager and deposit.
    function _assignManagerAndDeposit() internal {
        // Call the internal `_assignManager` helper function.
        _assignManager();

        // Call the internal `depositAsUser1` helper function.
        _depositAsUser1();

        // Call the internal `depositAsUser2` helper function.
        _depositAsUser2();
    }

    /// @notice Adds the rebalancer's address to the strategy manager.
    function _addRebalancer() internal {
        // Emit the event RebalancerAdded, and prank as the admin.
        vm.expectEmit(true, true, false, false);
        emit ManagerTypes.RebalancerAdded(ADMIN, address(s_rebalancer));
        vm.prank(ADMIN);
        s_strategyManager.addRebalancer(address(s_rebalancer));
    }

    /// @notice Fast-forwards the block timestamp by a day.
    function _postponeTimestamp() internal {
        // Postpone timestamp by 1 day.
        vm.warp(block.timestamp + 1 days);
    }

    // ======================================== Unit Test: KingYieldAggregatorUSD External Write Function ======================
    /// @notice Test to ensure the king can burn tokens.
    function testBurn_Succeeds() public {
        // Prank as the king.
        vm.prank(KING);
        s_mockTokenTest.burn(ONE_THOUSAND_MT);

        /**
         * Assert the king's balance is equal to 99,995,000.
         *     Transferred 2000 token to voter1 and voter 2, then burned 1000.
         */
        assertEq(s_mockTokenTest.balanceOf(KING), TOTAL_SUPPLY - (ONE_THOUSAND_MT * 3));
    }
}
