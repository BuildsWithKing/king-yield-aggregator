// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

/// @title StrategyManager - Strategy manager contract for KingYieldAggregator.
/// @author Michealking (@BuildsWithKing).
/**
 * @notice Created on the 27th of Nov, 2025.
 *
 * @dev     Registers strategies, points to active strategy,
 *          and handles deposits/Withdrawals to/from the active strategy.
 *
 *          Inherits `InvalidAddress` custom error from KingClaimMistakenETH.
 */

/// @notice Imports the asset, strategy, strategy manager's interface, pause module, Types contract, shared utilities and non-zero address library.
import {IERC20} from "buildswithking-security/tokens/ERC20/interfaces/IERC20.sol";
import {IStrategy} from "./interfaces/IStrategy.sol";
import {IStrategyManager} from "./interfaces/IStrategyManager.sol";
import {KingablePausable} from "buildswithking-security/access/extensions/KingablePausable.sol";
import {ManagerTypes} from "./types/ManagerTypes.sol";
import {Utils} from "./Utils.sol";
import {KingCheckAddressLib} from "buildswithking-security/access/utils/KingCheckAddressLib.sol";

contract StrategyManager is IStrategyManager, Utils, ManagerTypes, KingablePausable {
    // ======================================================= State Variables ======================================================
    /// @notice Records the token's contract address.
    IERC20 public immutable s_asset;

    /// @notice Maps id to strategies addresses.
    /// @dev Maps Id => Strategy addresses.
    mapping(uint256 => IStrategy) public s_strategies;

    // ===================================================== Constructor =============================================================
    /// @notice Sets the king, admin, asset, and vault's address at deployment.
    /// @dev KingAccessControlLite is KingablePausable's parent contract. KingCheckAddressLib internally checks for zero admin's address.
    /// @param _king The king's address.
    /// @param _admin The strategy manager admin's address.
    /// @param _asset The asset's contract address.
    /// @param _vault The vault's address.
    constructor(address _king, address _admin, address _asset, address _vault) KingablePausable(_king) {
        // Call the internal library `ensureNonZero` function.
        KingCheckAddressLib.ensureNonZero(_asset);

        // Call the internal library `ensureNonZero` function.
        KingCheckAddressLib.ensureNonZero(_vault);

        // Assign the admin.
        s_managerAdmin = _admin;

        // Call KingAccessControlLite internal `_grantRole` function.
        _grantRole(ADMIN_ROLE, _admin);

        // Assign asset.
        s_asset = IERC20(_asset);

        // Assign the vault's address.
        i_vault = _vault;
    }

    // ======================================================== Modifier ============================================================
    /// @notice Ensures only the vault can call.
    /// @dev Restricts access to only the vault's address.
    modifier onlyVault() {
        // Revert if the caller is not the vault's address.
        if (msg.sender != i_vault) {
            revert UnauthorizedAccess(msg.sender);
        }
        _;
    }

    // ======================================================== Internal Helper Function ============================================
    /// @notice Checks for active strategy.
    function _checkActiveStrategy() internal view {
        // Revert if there's no active strategy.
        if (s_activeStrategyId == 0) {
            revert NoActiveStrategy();
        }
    }

    // =================================================== King's External Write Function ==========================================
    /// @notice Assigns the admin's role. Callable only by the king.
    /// @dev KingCheckAddressLib internally checks for zero address. Emits the event RoleRevoked & RoleGranted.
    /// @param _admin The admin's address.
    function assignAdmin(address _admin) external onlyKing {
        // Exit if the address is the current admin's address.
        if (s_managerAdmin == _admin) {
            return;
        }

        // Revoke the current admin's role.
        _revokeRole(ADMIN_ROLE, s_managerAdmin);

        // Assign the new admin.
        s_managerAdmin = _admin;

        // Call KingAccessControlLite internal `grantRole` function.
        _grantRole(ADMIN_ROLE, _admin);
    }

    // ========================================================= King or Admin's External Write Functions ============================
    /// @notice Adds new strategy. Callable only by the king or the admin.
    /// @param strategy The strategy's address.
    function addStrategy(address strategy) external onlyRole(ADMIN_ROLE) validateStrategy(strategy) {
        // Call the internal Library `ensureNonZero` function.
        KingCheckAddressLib.ensureNonZero(strategy);

        // Assign newStrategy.
        IStrategy newStrategy = IStrategy(strategy);

        // Check if strategy already exists
        uint256 newId = s_lifetimeStrategies + 1;
        for (uint256 i = 1; i < newId;) {
            if (address(s_strategies[i]) == strategy) {
                revert StrategyAlreadyExists(strategy);
            }
            unchecked {
                ++i;
            }
        }

        // Store the strategy
        s_strategies[newId] = newStrategy;

        // Update life time strategies.
        s_lifetimeStrategies = newId;

        // Emit the event StrategyAdded.
        emit StrategyAdded(newId, strategy);
    }

    /// @notice Removes strategy. Callable only by the king or the admin.
    /// @param strategy The strategy's address.
    function removeStrategy(address strategy) external onlyRole(ADMIN_ROLE) validateStrategy(strategy) {
        // Call the internal library `ensureNonZero` function.
        KingCheckAddressLib.ensureNonZero(strategy);

        // Assign strategyId.
        uint256 strategyId;

        // Assign found and set to false.
        bool found = false;

        // Read all strategies ever added.
        uint256 totalStrategies = s_lifetimeStrategies;

        // Check if strategy exists, if strategy still has deposit revert.
        for (uint256 i = 1; i <= totalStrategies;) {
            if (address(s_strategies[i]) == strategy) {
                // Read the strategy's balance.
                uint256 balance = s_asset.balanceOf(strategy);
                if (balance > 0) {
                    revert MustWithdrawBeforeRemoval(strategy, balance);
                }
                strategyId = i;
                found = true;
                break; // Exit Loop once found.
            }
            // Used `unchecked` since overFlow is impossible here.
            unchecked {
                ++i;
            }
        }

        // Revert if strategy wasn't found.
        if (!found) {
            revert StrategyNotFound(strategy);
        }

        // Delete the strategy.
        delete s_strategies[strategyId];

        // If the strategy is the active strategy, Set active strategy to zero.
        if (strategyId == s_activeStrategyId) {
            s_activeStrategyId = 0;
        }

        // Emit the event StrategyRemoved.
        emit StrategyRemoved(strategyId, strategy);
    }

    /// @notice Sets an active strategy. Callable only by the king or the admin.
    /// @param id The strategy's id.
    function setActiveStrategy(uint256 id) external onlyRole(ADMIN_ROLE) {
        // Revert if id is equal to zero or greater than lifetime strategies.
        if (id == 0 || id > s_lifetimeStrategies) {
            revert InvalidId(id);
        }

        // Check if strategy was deleted before setting as active.
        if (address(s_strategies[id]) == address(0)) {
            revert StrategyNotFound(address(0));
        }

        // Read the old active strategy id.
        uint256 oldActiveId = s_activeStrategyId;

        // Exit if id is already active.
        if (id == oldActiveId) {
            return;
        }

        // Set the new active strategy.
        s_activeStrategyId = id;

        // Emit the event ActiveStrategyChanged.
        emit ActiveStrategyChanged(oldActiveId, id);
    }

    /// @notice Adds the rebalancer's address. Callable only by the king or the admin.
    /// @param _rebalancer The rebalancer's address.
    function addRebalancer(address _rebalancer) external onlyRole(ADMIN_ROLE) {
        // Call the internal library `ensureNonZero` function.
        KingCheckAddressLib.ensureNonZero(_rebalancer);

        // Revert if `_rebalancer` is an Externally owned account.
        if (_rebalancer.code.length == 0) {
            revert InvalidAddress(_rebalancer);
        }

        // Revert if rebalancer is active.
        if (s_rebalanceStatus) {
            revert ActiveRebalancer();
        }

        // Assign rebalancer.
        s_rebalancer = _rebalancer;

        // Emit the event RebalancerAdded.
        emit RebalancerAdded(msg.sender, _rebalancer);
    }

    // =================================================== Vault's External Write Functions =========================================
    /// @notice Deposits `amount` into the active strategy. Callable only by the vault.
    /// @param amount The amount of token to be deposited.
    function depositToActive(uint256 amount) external nonReentrant onlyVault whenActive validateAmount(amount) {
        // Read the active strategy's id.
        IStrategy strategy = s_strategies[s_activeStrategyId];

        // Read the asset data and store in a memory `asset`.
        IERC20 asset = s_asset;

        /**
         * Call the internal `_safeTransferFrom` helper function
         * and transfer the amount from the caller to this contract.
         */
        _safeTransferFrom(asset, msg.sender, address(this), amount);

        // Approve the strategy.
        asset.approve(address(strategy), amount);

        // Call the strategy's deposit function.
        strategy.deposit(amount);

        // Set the strategy's approved amount to zero.
        asset.approve(address(strategy), 0);

        // Emit the event DepositedToStrategy.
        emit DepositedToStrategy(s_activeStrategyId, address(strategy), amount, msg.sender);
    }

    /// @notice Withdraws `amount` from the active strategy back to the caller. Callable only by the vault.
    /// @param amount The amount of token to be withdrawn from the strategy.
    function withdrawFromActive(uint256 amount) external nonReentrant onlyVault whenActive validateAmount(amount) {
        // Call the internal `_checkActiveStrategy` helper function.
        _checkActiveStrategy();

        // Read the active strategy's id.
        IStrategy strategy = s_strategies[s_activeStrategyId];

        // Withdraw the requested `amount` from the strategy to this contract.
        uint256 withdrawn = strategy.withdrawTo(address(this), amount);

        // Revert if withdrawn is less than `amount`.
        if (withdrawn < amount) {
            revert InsufficientWithdrawal(withdrawn, amount);
        }

        // Call the internal `_safeTransfer` helper function and transfer the amount to the caller.
        _safeTransfer(s_asset, msg.sender, amount);

        // Emit the event withdrawnFromStrategy.
        emit WithdrawnFromStrategy(s_activeStrategyId, address(strategy), withdrawn, msg.sender);
    }

    /// @notice Withdraws the entire deposit from the strategy to the vault. Callable only by the vault.
    /// @dev Emergency withdrawal to the vault.
    function emergencyWithdrawAll() external nonReentrant onlyVault {
        // Read the active strategy id.
        uint256 activeId = s_activeStrategyId;

        // Read the active strategy's address.
        address strategy = address(s_strategies[s_activeStrategyId]);

        // Read the asset balance held by the active strategy.
        uint256 balance = s_asset.balanceOf(strategy);

        // Revert if the active strategy's balance is equal to zero.
        if (balance == 0) {
            revert InsufficientWithdrawal(balance, balance);
        }

        // Withdraw the entire balance to the vault.
        s_strategies[s_activeStrategyId].withdrawAllTo(i_vault);

        // Emit the event WithdrawnFromStrategy.
        emit WithdrawnFromStrategy(activeId, strategy, balance, i_vault);
    }

    // =========================================================== Rebalancer's Write Function ===========================================
    /// @notice Rebalances asset from the current strategy id to the best strategy id.
    /// @dev Emits the event Rebalanced on the Rebalancer `performRebalance` function.
    /// @param fromId The current strategy's id.
    /// @param toId The best strategy's id.
    function rebalanceFromTo(uint256 fromId, uint256 toId) external nonReentrant whenActive {
        // Revert if the caller is not the rebalancer's address.
        if (msg.sender != s_rebalancer) {
            revert UnauthorizedAccess(msg.sender);
        }

        // Revert if fromId is equal to zero or greater than lifetime strategies.
        if (fromId == 0 || fromId > s_lifetimeStrategies) {
            revert InvalidId(fromId);
        }

        // Revert if toId is equal to zero or greater than lifetime strategies.
        if (toId == 0 || toId > s_lifetimeStrategies) {
            revert InvalidId(toId);
        }

        // Revert if fromId is the same as toId.
        if (fromId == toId) {
            revert SameStrategy();
        }

        // Revert if strategy was deleted.
        if (address(s_strategies[fromId]) == address(0) || address(s_strategies[toId]) == address(0)) {
            revert StrategyNotFound(address(0));
        }

        // Set rebalancer's status to active.
        s_rebalanceStatus = true;

        // Withdraw everything from the old strategy to this contract.
        uint256 withdrawn = s_strategies[fromId].withdrawAllTo(address(this));
        if (withdrawn == 0) {
            // Reset rebalance status before reverting.
            s_rebalanceStatus = false;
            revert NothingToRebalance();
        }

        // Emit the event WithdrawnFromStrategy.
        emit WithdrawnFromStrategy(fromId, address(s_strategies[fromId]), withdrawn, address(this));

        // Read the asset data and store in a memory `asset`.
        IERC20 asset = s_asset;

        // Approve withdrawn to the best strategy.
        asset.approve(address(s_strategies[toId]), withdrawn);

        // Deposit asset to the best strategy.
        s_strategies[toId].deposit(withdrawn);

        // Set the best strategy's approve amount to zero.
        asset.approve(address(s_strategies[toId]), 0);

        // Emit the event DepositedToStrategy.
        emit DepositedToStrategy(toId, address(s_strategies[toId]), withdrawn, address(this));

        // Set rebalancer status to not active.
        s_rebalanceStatus = false;

        // Update the active strategy.
        s_activeStrategyId = toId;

        // Emit the event ActiveStrategyChanged.
        emit ActiveStrategyChanged(fromId, toId);
    }

    // ======================================================== External Read Functions ===============================================
    /// @notice Returns the total assets across all strategies.
    /// @return sum The total assets across all strategies.
    function totalDeployed() external view returns (uint256 sum) {
        // Read the total number of strategies that has ever been added.
        uint256 totalStrategies = s_lifetimeStrategies;

        // Loop through all strategies and read their total assets.
        for (uint256 i = 1; i <= totalStrategies;) {
            // Skip deleted strategies.
            if (address(s_strategies[i]) != address(0)) {
                sum += s_strategies[i].totalAssets();
            }

            // Used `unchecked` since overFlow is impossible here.
            unchecked {
                ++i;
            }
        }
    }

    /// @notice Returns the active strategy's address.
    /// @return strategy The active strategy's address.
    function activeStrategy() external view returns (address strategy) {
        return strategy = address(s_strategies[s_activeStrategyId]);
    }

    /// @notice Returns the active strategy's Id.
    /// @return id The active strategy's Id.
    function activeStrategyId() external view returns (uint256 id) {
        return s_activeStrategyId;
    }

    /// @notice Returns strategies Annual Percentage Rate (APRs).
    /// @return aprs The annual percentage rate of existing strategies.
    function strategyAPRs() external view returns (uint256[] memory aprs) {
        // Read the total number of strategies that has ever been added.
        uint256 totalStrategies = s_lifetimeStrategies;

        // Assign activeCount.
        uint256 activeCount = 0;

        // Loop through total stategies and only count non-deleted.
        for (uint256 i = 1; i <= totalStrategies;) {
            if (address(s_strategies[i]) != address(0)) {
                // Increment activeCount.
                unchecked {
                    ++activeCount;
                }
            }
            // Increment i.
            unchecked {
                ++i;
            }
        }

        // Create a new array for the active strategies APRs.
        aprs = new uint256[](activeCount);

        // Assign index.
        uint256 index = 0;

        // Loop through all strategies ever added and collect APRs from active ones.
        for (uint256 i = 1; i <= totalStrategies;) {
            // Skip deleted strategies.
            if (address(s_strategies[i]) != address(0)) {
                // Read every strategy's current APR.
                aprs[index] = s_strategies[i].currentAPR();
                unchecked {
                    ++index;
                }
            }
            // Used `unchecked` since overFlow is impossible here.
            unchecked {
                ++i;
            }
        }
    }
}
