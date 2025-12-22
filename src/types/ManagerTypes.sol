// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

/// @title ManagerTypes - Types contract for Strategy Manager.
/// @author Michealking (@BuildsWithKing).
/**
 * @notice Created on the 24th of Nov, 2025.
 *
 *  @dev  This contract handles strategy manager's state variables, and events.
 */
abstract contract ManagerTypes {
    // =================================== State Variables ====================================
    /// @notice Records the strategy manager admin's address.
    address public s_managerAdmin;

    /// @notice Records the admin's role.
    bytes32 public constant ADMIN_ROLE = keccak256("ADMIN_ROLE");

    /// @notice Records the vault's address.
    address public immutable i_vault;

    /// @notice Records the rebalancer's address.
    address public s_rebalancer;

    /// @notice Records the rebalancer's state.
    bool public s_rebalanceStatus;

    /// @notice Records the active strategy's Id.
    uint256 internal s_activeStrategyId;

    /// @notice Tracks the total numbers of strategies that has ever been added.
    /// @dev Tracks total strategies ever added (increment-only).
    uint256 public s_lifetimeStrategies;

    // ================================== Events ==============================================
    /// @notice Emitted once a strategy is added.
    /// @param id The strategy's identification number.
    /// @param strategy The strategy's address.
    event StrategyAdded(uint256 indexed id, address indexed strategy);

    /// @notice Emitted once a strategy is removed.
    /// @param id The strategy's identification number.
    /// @param strategy The strategy's address.
    event StrategyRemoved(uint256 indexed id, address indexed strategy);

    /// @notice Emitted once the rebalancer is added.
    /// @param caller The king or admin's address.
    /// @param rebalancer The rebalancer's address.
    event RebalancerAdded(address indexed caller, address indexed rebalancer);

    /// @notice Emitted once an active strategy is changed.
    /// @param oldId The old strategy's identificaton number.
    /// @param newId The new strategy's identificaton number.
    event ActiveStrategyChanged(uint256 indexed oldId, uint256 indexed newId);

    /// @notice Emitted once funds are deposited into the active strategy.
    /// @param id The active strategy's identificaton number.
    /// @param amount The amount deposited to the active strategy.
    /// @param caller The caller's address.
    event DepositedToStrategy(uint256 indexed id, address indexed strategy, uint256 amount, address indexed caller);

    /// @notice Emitted once the vault or strategy manager withdraws from the active strategy.
    /// @param id The active strategy's identificaton number.
    /// @param strategy The strategy's address.
    /// @param amount The amount withdrawn.
    /// @param caller The caller's address.
    event WithdrawnFromStrategy(uint256 indexed id, address indexed strategy, uint256 amount, address indexed caller);
}
