// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

/// @title VaultTypes - Types contract for VaultCore.
/// @author Michealking (@BuildsWithKing).
/**
 * @notice Created on the 24th of Nov, 2025.
 *
 *  @dev  This contract handles state variables, mappings and events.
 */
abstract contract VaultTypes {
    // =================================== State Variables ====================================
    /// @notice Records the total number of shares.
    uint256 public s_totalShares;

    /// @notice Records the vault admin's address.
    address public s_vaultAdmin;

    /// @notice Records the admin's role.
    bytes32 public constant ADMIN_ROLE = keccak256("ADMIN_ROLE");

    // =================================== Mapping ============================================
    /// @notice Maps users address to their respective shares.
    mapping(address => uint256) public s_shares;

    // ================================== Events ==============================================
    /// @notice Emitted once a user deposits an asset.
    /// @param user The user's address.
    /// @param assets The amount of asset deposited.
    /// @param sharesMinted The shares minted.
    event Deposited(address indexed user, uint256 assets, uint256 sharesMinted);

    /// @notice Emitted once a user withdraws an asset.
    /// @param user The user's address.
    /// @param assets The amount of asset withdrawn.
    /// @param sharesBurned The shares burned.
    event Withdrawn(address indexed user, uint256 assets, uint256 sharesBurned);

    /// @notice Emitted once a strategy manager is assigned.
    /// @param oldManager The old manager's address.
    /// @param newManager The new manager's address.
    event StrategyManagerAssigned(address indexed oldManager, address indexed newManager);
}
