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
 *          Inherits most custom errors from KingClaimMistakenETH.
 */

/// @notice Imports the asset and strategy interface, pause module, Types contract, shared utilities and non-zero address library.
import {IERC20} from "buildswithking-security/tokens/ERC20/interfaces/IERC20.sol";
import {IStrategy} from "./interfaces/IStrategy.sol";
import {KingPausable} from "buildswithking-security/access/extensions/KingPausable.sol";
import {ManagerTypes} from "./Types/ManagerTypes.sol";
import {Utils} from "./Utils.sol";
import {KingCheckAddressLib} from "buildswithking-security/access/utils/KingCheckAddressLib.sol";

contract StrategyManager is Utils, ManagerTypes, KingPausable {
    // ======================================================= State Variables ======================================================
    /// @notice Records the token's contract address.
    IERC20 public immutable s_asset;

    /// @notice Maps id to strategies addresses.
    /// @dev Maps Id => Strategy addresses.
    mapping(uint256 => IStrategy) public s_strategies;

    // ===================================================== Constructor =============================================================
    /// @notice Sets the king, admin, asset, and vault's address at deployment.
    /// @dev KingAccessControlLite is KingPausable's parent contract. KingCheckAddressLib internally checks for zero admin's address.
    /// @param _king The king's address.
    /// @param _admin The strategy manager admin's address.
    /// @param _asset The asset's contract address.
    /// @param _vault The vault's address.
    constructor(address _king, address _admin, address _asset, address _vault) KingPausable(_king) {
        // Call the internal Library `ensureNonZero` function.
        KingCheckAddressLib.ensureNonZero(_asset);

        // Call the internal Library `ensureNonZero` function.
        KingCheckAddressLib.ensureNonZero(_vault);

        // Assign the admin.
        s_managerAdmin = _admin;

        // Call KingAccessControlLite internal `_grantRole` function.
        _grantRole(ADMIN_ROLE, _admin);

        // Assign asset.
        s_asset = IERC20(_asset);

        // Assign the vault's address.
        s_vault = _vault;
    }

    // ======================================================== Modifier ============================================================
    /// @notice Ensures only the vault and this contract address can call.
    modifier onlyAuthorized() {
        // Revert if the caller is not the vault or this contract address.
        if (msg.sender != s_vault && msg.sender != address(this)) {
            revert UnauthorizedAccess(msg.sender);
        }
        _;
    }

    /// @notice Ensures only the rebalancer's contract address can call.
    modifier onlyRebalancer() {
        // Revert if the caller is not the rebalancer's address.
        if (msg.sender != s_rebalancer) {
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
        // Return if the address is the current admin's address.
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

    // ========================================================= King and Admin's External Write Functions ==============================
    /// @notice Adds new strategy. Callable only by the king and the admin.
    /// @param strategy The strategy's address.
    function addStrategy(address strategy) external onlyRole(ADMIN_ROLE) {
        // Call the internal Library `ensureNonZero` function.
        KingCheckAddressLib.ensureNonZero(strategy);

        // Revert if strategy is an EOA.
        if (strategy.code.length == 0) {
            revert InvalidAddress(strategy);
        }

        // Assign newStrategy.
        IStrategy newStrategy = IStrategy(strategy);

        // Check if strategy already exists
        uint256 length = s_lifetimeStrategies;
        for (uint256 i = 1; i < length;) {
            if (address(s_strategies[i]) == strategy) {
                revert StrategyAlreadyExists(strategy);
            }
            unchecked {
                ++i;
            }
        }

        // Store the strategy
        s_strategies[length] = newStrategy;

        // Increment lifetimeStrategies counter.
        unchecked {
            s_lifetimeStrategies = length + 1;
        }

        // Emit the event StrategyAdded.
        emit StrategyAdded(length + 1, strategy);
    }

    /// @notice Sets an active strategy. Callable only by the king and the admin.
    /// @param id The strategy's id.
    function setActiveStrategy(uint256 id) external onlyRole(ADMIN_ROLE) {
        // Revert if id is greater than lifetime strategies.
        if (id > s_lifetimeStrategies) {
            revert InvalidId(id);
        }

        // Return if id is already active.
        if (id == s_activeStrategyId) {
            return;
        }

        // Read the old active strategy id.
        uint256 oldId = s_activeStrategyId;

        // Set the new active strategy.
        s_activeStrategyId = id;

        // Emit the event ActiveStrategyChanged.
        emit ActiveStrategyChanged(oldId, id);
    }

    /// @notice Adds the rebalancers.
    /// @param _rebalancer The rebalancer's address.
    function addRebalancer(address _rebalancer) external onlyRole(ADMIN_ROLE) {
        // Call the internal Library `ensureNonZero` function.
        KingCheckAddressLib.ensureNonZero(_rebalancer);

        // Revert if `_rebalancer` is an Externally owned account.
        if (_rebalancer.code.length == 0) {
            revert InvalidAddress(_rebalancer);
        }

        // Assign rebalancer.
        s_rebalancer = _rebalancer;

        // Emit the event RebalancerAdded.
        emit RebalancerAdded(msg.sender, _rebalancer);
    }

    // ======================================================== External Write Functions ==============================================
    /// @notice Deposits `amount` into the active strategy.
    /// @param amount The amount of token to be deposited.
    function depositToActive(uint256 amount) external validateAmount(amount) onlyAuthorized whenActive nonReentrant {
        // Call the internal `_checkActiveStrategy` helper function.
        _checkActiveStrategy();

        // Read the active strategy's id.
        IStrategy strategy = s_strategies[s_activeStrategyId];

        /**
         * Call the internal `_safeTransferFrom` helper function
         *     and transfer the amount from the caller to the strategy.
         */
        _safeTransferFrom(s_asset, msg.sender, address(strategy), amount);

        // Emit the event DepositedToStrategy.
        emit DepositedToStrategy(s_activeStrategyId, address(strategy), amount, msg.sender);
    }

    /// @notice Withdraws `amount` from the active strategy back to the caller.
    /// @param amount The amount of token to be withdrawn from the strategy.
    function withdrawFromActive(uint256 amount)
        external
        validateAmount(amount)
        onlyAuthorized
        whenActive
        nonReentrant
    {
        // Call the internal `_checkActiveStrategy` helper function.
        _checkActiveStrategy();

        // Read the active strategy's id.
        IStrategy strategy = s_strategies[s_activeStrategyId];

        // Withdraw the entire balance from the strategy.
        amount = strategy.withdrawAllTo(address(this));

        // Call the internal `_safeTransfer` helper function and transfer the amount to the caller.
        _safeTransfer(s_asset, msg.sender, amount);

        // Emit the event withdrawnFromStrategy.
        emit WithdrawnFromStrategy(s_activeStrategyId, address(strategy), amount, msg.sender);
    }

    /// @notice Rebalances asset from the current strategy id to the best strategy id.
    /// @param fromId The current strategy's id.
    /// @param toId The best strategy's id.
    function rebalanceFromTo(uint256 fromId, uint256 toId) external onlyRebalancer whenActive nonReentrant {
        // Revert if fromId is greater than lifetime strategies.
        if (fromId > s_lifetimeStrategies) {
            revert InvalidId(fromId);
        }

        // Revert if toId is greater than lifetime strategies.
        if (toId > s_lifetimeStrategies) {
            revert InvalidId(toId);
        }

        // Withdraw from the current strategy to the vault.
        uint256 withdrawn = s_strategies[fromId].withdrawAllTo(address(this));

        // Read the asset data and store in memory `asset`.
        IERC20 asset = s_asset;

        // Set the best strategy's id approval to zero.
        asset.approve(address(s_strategies[toId]), 0);

        // Approve the withdrawn amount to the best strategy id.
        asset.approve(address(s_strategies[toId]), withdrawn);

        // Deposit asset to the best strategy.
        s_strategies[toId].deposit(withdrawn);

        // Update the active strategy.
        s_activeStrategyId = toId;
    }

    // ======================================================== External Read Functions ===============================================
    /// @notice Returns the total assets across all strategies.
    /// @return sum The total assets across all strategies.
    function totalDeployed() external view returns (uint256 sum) {
        // Read the total number of strategies that has ever been added.
        uint256 totalStrategies = s_lifetimeStrategies;

        // Loop through all strategies and read their total assets.
        for (uint256 i = 1; i <= totalStrategies;) {
            sum += s_strategies[i].totalAssets();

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

    /// @notice Returns the strategy's Annual Percentage Rate (APRs).
    /// @return aprs The strategy's APRs.
    function strategyAPRs() external view returns (uint256[] memory aprs) {
        // Read the total number of strategies that has ever been added.
        uint256 totalStrategies = s_lifetimeStrategies;

        // Create a new array for the total strategies.
        aprs = new uint256[](totalStrategies);

        // Loop through all strategies ever added.
        for (uint256 i = 1; i <= totalStrategies;) {
            // Read every strategy's current APR.
            aprs[i - 1] = s_strategies[i].currentAPR();

            // Used `unchecked` since overFlow is impossible here.
            unchecked {
                ++i;
            }
        }
    }
}
