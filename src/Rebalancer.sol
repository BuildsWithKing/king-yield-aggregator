// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

/// @title Rebalancer - Rebalancer contract for KingYieldAggregator.
/// @author Michealking (@BuildsWithKing)
/// @notice Rebalances funds across multiple strategies to maximize APR automatically.
/// @dev Fully integrated with StrategyManager and King-style access control.

/**
 * @notice Created on the 4th of Dec, 2025.
 *
 *         Imports strategymanager's interface, pause module, shared utilities contracts and non-zero address library.
 */
import {IStrategyManagerRebalancer} from "./interfaces/IStrategyManagerRebalancer.sol";
import {KingablePausable} from "buildswithking-security/access/extensions/KingablePausable.sol";
import {Utils} from "./Utils.sol";
import {KingCheckAddressLib} from "buildswithking-security/access/utils/KingCheckAddressLib.sol";

contract Rebalancer is Utils, KingablePausable {
    // ========================================== State Variables ==========================================
    /// @notice Records the strategy manager's contract address.
    IStrategyManagerRebalancer public immutable i_manager;

    /// @notice Records the rebalancer admin's address.
    address public s_rebalancerAdmin;

    /// @notice Role identifier for rebalancer administrators.
    bytes32 public constant REBALANCER_ADMIN = keccak256("REBALANCER_ADMIN");

    /// @notice Records the last rebalanced timestamp.
    uint256 public lastRebalance;

    /// @notice Records the minimum rebalance internal.
    uint256 public constant MIN_INTERVAL = 1 hours;

    // ========================================= Events ===================================================
    /// @notice Emitted once rebalancing is planned.
    /// @param fromStrategyId The old strategy's id.
    /// @param toStrategyId The new strategy's id.
    event RebalancePlanned(uint256 indexed fromStrategyId, uint256 indexed toStrategyId);

    /// @notice Emitted once rebalancing has occurred.
    /// @param fromStrategyId The old strategy's id.
    /// @param toStrategyId The new strategy's id.
    /// @param rebalancedAt The rebalanced timestamp.
    /// @param caller The king, admin or rebalancer's address.
    event Rebalanced(
        uint256 indexed fromStrategyId, uint256 indexed toStrategyId, uint256 rebalancedAt, address indexed caller
    );

    // =========================================== Constructor =============================================
    /// @notice Sets the king, admin, and manager address at deployment.
    /// @dev KingAccessControlLite is KingablePausable's parent contract. KingCheckAddressLib internally checks for zero admin's address.
    /// @param _king The king's address.
    /// @param _admin The admin's address.
    /// @param _manager The strategy manager's contract address.
    constructor(address _king, address _admin, address _manager) KingablePausable(_king) {
        // Call the internal Library `ensureNonZero` function.
        KingCheckAddressLib.ensureNonZero(_manager);

        // Assign the admin.
        s_rebalancerAdmin = _admin;

        // Call KingAccessControlLite internal `_grantRole` function.
        _grantRole(REBALANCER_ADMIN, _admin);

        // Assign manager.
        i_manager = IStrategyManagerRebalancer(payable(_manager));
    }

    // ============================================= Internal Helper Functions ===============================
    /// @notice Selects the strategy with the highest APR.
    /// @return bestId The identification number of the strategy with the highest APR.
    function _selectBestStrategy() internal view returns (uint256 bestId) {
        // Read all strategies APR.
        uint256[] memory aprs = i_manager.strategyAPRs();

        // Revert if there's no strategies.
        if (aprs.length == 0) {
            revert ZeroStrategies();
        }

        // Assign zero as the best APR.
        uint256 bestAPR = 0;

        // Loop through all strategies APRs.
        for (uint256 i = 1; i < aprs.length;) {
            if (aprs[i] > bestAPR) {
                bestAPR = aprs[i];
                // +1 because strategy manager's indices start at 1.
                bestId = i + 1;
            }

            // Used `unchecked` since overFlow is impossible here.
            unchecked {
                ++i;
            }
        }
    }

    /// @notice Ensures there is an active strategy.
    function _checkActiveStrategy() internal view {
        // Revert if the manager's address is the zero address.
        if (i_manager.activeStrategy() == address(0)) {
            revert NoActiveStrategy();
        }
    }

    // =================================================== King's External Write Function ======================
    /// @notice Assigns the admin's role. Callable only by the king.
    /// @dev KingCheckAddressLib internally checks for zero address. Emits the event RoleRevoked & RoleGranted.
    /// @param _admin The admin's address.
    function assignAdmin(address _admin) external onlyKing {
        // Return if the address is the current admin's address.
        if (s_rebalancerAdmin == _admin) {
            return;
        }

        // Revoke the current admin's role.
        _revokeRole(REBALANCER_ADMIN, s_rebalancerAdmin);

        // Assign the new admin.
        s_rebalancerAdmin = _admin;

        // Call KingAccessControlLite internal `grantRole` function.
        _grantRole(REBALANCER_ADMIN, _admin);
    }

    // ============================================ King or Admin's External Write Function =====================
    /// @notice Performs the rebalance to the strategy with the highest APR.
    /**
     * @dev Steps:
     *        1. Check last rebalanced timestamp.
     *        2. Ensure active strategy exists.
     *        3. Read the current strategy's Id.
     *        4. Read the best strategy's Id.
     *        5. Call the `rebalanceFromTo` function in strategy manager.
     *        6. Assign lastRebalance.
     */
    function performRebalance() external nonReentrant onlyRole(REBALANCER_ADMIN) {
        // Revert if the current time is less than the last rebalanced time plus the minimum interval.
        if (block.timestamp < lastRebalance + MIN_INTERVAL) {
            revert CooldownIsActive();
        }

        // Call the internal `_checkActiveStrategy` function.
        _checkActiveStrategy();

        // Read the current strategy's Id.
        uint256 currentStrategyId = i_manager.activeStrategyId();

        // Read the strategy with the best APR.
        uint256 bestStrategyId = _selectBestStrategy();

        // Emit the event RebalancePlanned.
        emit RebalancePlanned(currentStrategyId, bestStrategyId);

        // Assign the lastRebalance.
        lastRebalance = block.timestamp;

        // Call the `rebalanceFromTo` function in strategy manager.
        i_manager.rebalanceFromTo(currentStrategyId, bestStrategyId);

        // Emit the event Rebalanced.
        emit Rebalanced(currentStrategyId, bestStrategyId, lastRebalance, msg.sender);
    }
}
