// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

/// @title BaseTest - BaseTest contract for KingYieldAggregator.
/// @author Michealking (@BuildsWithKing).
/// @notice Created on the 10th of Dec, 2025.

/**
 * @notice Imports Test from forge standard library, MockTokenTest, DummyContract, Types, Utils, VaultCore,
 *             StrategyManager, Rebalancer, AaveStrategyMock, CompoundStrategyMock contract and IERC20 interface.
 */
import {Test} from "forge-std/Test.sol";
import {MockTokenTest} from "./MockTokenTest.t.sol";
import {DummyContract} from "./DummyContract.t.sol";
import {ManagerTypes} from "../src/Types/ManagerTypes.sol";
import {StrategyTypes} from "../src/Types/StrategyTypes.sol";
import {VaultTypes} from "../src/Types/VaultTypes.sol";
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
    MockTokenTest public s_mockTokenTest;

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

    /// @notice Assigns s_aaveAprScaled, s_compoundAprScaled, STARTING_BALANCE, ETH_AMOUNT, and ONE_THOUSAND_MT
    uint256 internal s_aaveAprScaled = 100;
    uint256 internal s_compoundAprScaled = 200;
    uint256 internal constant STARTING_BALANCE = 10 ether;
    uint256 internal constant ETH_AMOUNT = 1 ether;
    uint256 internal constant ONE_THOUSAND_MT = 1000;

    // =============================================== Setup Function =============================================
    /// @notice This function runs before every other function.
    function setUp() public {
        // Create a new instance of MockTokenTest.
        s_mockTokenTest = new MockTokenTest(KING);

        // Create a new instance of DummyContractAddress.
        s_dummyContract = new DummyContract();

        /* Prank as the king and create a new instance of VaultCore, 
        StrategyManager, Rebalancer, AaveStrategyMock, CompoundStrategyMock.
        */
        vm.startPrank(KING);
        s_vaultCore = new VaultCore(KING, ADMIN, address(s_mockTokenTest));
        s_strategyManager = new StrategyManager(KING, ADMIN, address(s_mockTokenTest), address(s_vaultCore));
        s_rebalancer = new Rebalancer(KING, ADMIN, address(s_strategyManager));
        s_aaveStrategyMock = new AaveStrategyMock(address(s_mockTokenTest), s_aaveAprScaled);
        s_compoundStrategyMock = new CompoundStrategyMock(address(s_mockTokenTest), s_compoundAprScaled);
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

        // Prank and assign strategy manager as the admin.
        vm.prank(ADMIN);
        s_vaultCore.assignStrategyManager(address(s_strategyManager));

        // Prank and add strategies as the king.
        vm.startPrank(KING);
        s_strategyManager.addStrategy(address(s_aaveStrategyMock));
        s_strategyManager.addStrategy(address(s_compoundStrategyMock));
        vm.stopPrank();

        // Prank and set active strategy as the admin.
        vm.prank(ADMIN);
        s_strategyManager.setActiveStrategy(1);
    }
}
