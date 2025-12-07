// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

/// @title Rebalancer - Rebalancer for KingYieldAggregator. 
/// @author Michealking (@BuildsWithKing)
/// @notice Rebalances funds across multiple strategies to maximize APR automatically.
/// @dev Fully integrated with VaultCore and StrategyManager, Uses safe approvals and King-style access control.

/** @notice Created on the 4th of Dec, 2025. 

            Imports the asset's interface, vaultcore, strategymanager, 
            kingpausable, shared utilities contracts and non-zero address library. 
*/
import {IERC20} from "buildswithking-security/tokens/ERC20/interfaces/IERC20.sol";
import {VaultCore} from "./VaultCore.sol";
import {StrategyManager} from "./StrategyManager.sol";
import {KingPausable} from "buildswithking-security/access/extensions/KingPausable.sol";
import {Utils} from "./Utils.sol";
import {KingCheckAddressLib} from "buildswithking-security/access/utils/KingCheckAddressLib.sol";

contract Rebalancer is Utils, KingPausable {
    // ========================================== State Variables ==========================================
    /// @notice Records the vault's contract address.
    VaultCore public immutable s_vault;

    /// @notice Records the strategy manager's contract address.
    StrategyManager public immutable s_manager;

    /// @notice Records the asset's contract address.
    IERC20 public immutable s_asset;

    /// @notice Records the admin's address.
    address public s_admin;

    /// @notice Records the admin's role.
    bytes32 public constant REBALANCER_ADMIN = keccak256("REBALANCER_ADMIN");

    /// @notice Records the last rebalanced timestamp. 
    uint256 public lastRebalance;

    /// @notice Records the minimum rebalance internal.
    uint256 public constant MIN_INTERVAL = 1 hours;

    // ========================================= Events ====================================================
    /// @notice Emitted once rebalancing is planned.
    /// @param fromStrategy The old strategy's address.
    /// @param toStrategy The new strategy's address.
    event RebalancePlanned(uint256 indexed fromStrategy, uint256 indexed toStrategy);

    /// @notice Emitted once rebalancing has occurred.
    /// @param fromStrategy The old strategy's address.
    /// @param toStrategy The new strategy's address.
    /// @param rebalancedAt The rebalanced timestamp. 
    event Rebalanced(uint256 indexed fromStrategy, uint256 indexed toStrategy, uint256 rebalancedAt);

    // =========================================== Constructor ===============================================
    /// @notice Sets the king, admin, vault, manager and asset address at deployment.
    /// @dev KingAccessControlLite is KingPausable's parent contract. KingCheckAddressLib internally checks for zero admin's address.
    /// @param _king The king's address.
    /// @param _admin The admin's address.
    /// @param _vault The vault's contract address.
    /// @param _manager The strategy manager's contract address.
    /// @param _asset The asset's contract address.
    constructor(address _king, address _admin, address _vault, address _manager, address _asset) KingPausable(_king) {
        // Call the internal Library `ensureNonZero` function.
        KingCheckAddressLib.ensureNonZero(_vault);

        // Call the internal Library `ensureNonZero` function.
        KingCheckAddressLib.ensureNonZero(_manager);

        // Call the internal Library `ensureNonZero` function.
        KingCheckAddressLib.ensureNonZero(_asset);

        // Assign the admin.
        s_admin = _admin;

        // Call KingAccessControlLite internal `_grantRole` function.
        _grantRole(REBALANCER_ADMIN, _admin);

        // Assign manager.
        s_manager = StrategyManager(payable(_manager));

        // Assign asset.
        s_asset = IERC20(_asset);

        // Assign the vault's address.
        s_vault = VaultCore(payable(_vault));
    }

    // ============================================= Internal Helper Functions ===============================
    /// @notice Selects the strategy with the highest APR.
    /// @return bestId The identification number of the strategy with the highest APR.
    function _selectBestStrategy() internal view returns (uint256 bestId) {
        // Read all strategies APR.
        uint256[] memory aprs = s_manager.strategyAPRs();

        // Revert if there's no strategies. 
        if(aprs.length == 0) {
            revert ZeroStrategies();
        }

        // Assign zero as the best APR.
        uint256 bestAPR = 0;

        // Loop through all strategies APRs.
        for (uint256 i; i < aprs.length;) {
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
        if (s_manager.activeStrategy() == address(0)) {
            revert NoActiveStrategy();
        }
    }

    // =================================================== King's External Write Function ========================
    /// @notice Assigns the admin's role. Callable only by the king.
    /// @dev KingCheckAddressLib internally checks for zero address. Emits the event RoleRevoked & RoleGranted.
    /// @param _admin The admin's address.
    function assignAdmin(address _admin) external onlyKing {
        // Return if the address is the current admin's address.
        if (s_admin == _admin) {
            return;
        }

        // Revoke the current admin's role.
        _revokeRole(REBALANCER_ADMIN, s_admin);

        // Assign the new admin.
        s_admin = _admin;

        // Call KingAccessControlLite internal `grantRole` function.
        _grantRole(REBALANCER_ADMIN, _admin);
    }

    // ============================================ King and Admin's External Write Function ====================================
    /// @notice Performs the rebalance to the strategy with the highest APR.
    /**
     * @dev Steps:
              1. Check last rebalanced timestamp. 
     *        2. Ensure active strategy exists.
     *        3. Read the current strategy's Id.
     *        4. Read the best strategy's Id.
     *        5. If best strategy is the current strategy, exit.
     *        6. Call the `rebalanceFromTo` function in strategy manager.
              7. Assign lastRebalance.
     */
    function performRebalance() external onlyRole(REBALANCER_ADMIN) nonReentrant {
        // Revert if the current time is less than the last rebalanced time plus the minimum interval. 
        if(block.timestamp < lastRebalance + MIN_INTERVAL) {
            revert CooldownIsActive();
        }

        // Call the internal `_checkActiveStrategy` function.
        _checkActiveStrategy();

        // Read the current strategy's Id.
        uint256 currentStrategyId = s_manager.s_activeStrategyId();

        // Read the strategy with the best APR.
        uint256 bestStrategyId = _selectBestStrategy();

        // Revert if the currentStrategyId is equal to zero. 
        if(currentStrategyId == 0) {
            revert InvalidId(currentStrategyId);
        }

        // Revert if the bestStrategyId is equal to zero. 
        if(bestStrategyId == 0) {
            revert InvalidId(bestStrategyId);
        }

        // Return if the bestStrategyId is equal to the currentStrategyId.
        if (bestStrategyId == currentStrategyId) {
            return;
        }

        // Emit the event RebalancePlanned.
        emit RebalancePlanned(currentStrategyId, bestStrategyId);

        // Call the `rebalanceFromTo` function in strategy manager.
        s_manager.rebalanceFromTo(currentStrategyId, bestStrategyId);

        // Assign the lastRebalance. 
        lastRebalance = block.timestamp;

        // Emit the event Rebalanced.
        emit Rebalanced(currentStrategyId, bestStrategyId, lastRebalance);
    }
}
