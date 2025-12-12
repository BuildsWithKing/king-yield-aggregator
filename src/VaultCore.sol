// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

/// @title VaultCore - Core Logic for KingYieldAggregator.
/// @author Michealking (@BuildsWithKing).
/**
 * @notice Created on the 24th of Nov, 2025.
 *
 * @dev     This contracts handles users deposits, withdrawals and shares accounting.
 *
 *          Shares reflect both on-vault and deployed assets (if a `strategyManager` is set).
 *
 *             Inherits `InvalidAddress` custom errors from KingClaimMistakenETH.
 */

/// @notice Imports the asset interface, pause module, Types contract, shared utilities and non-zero address library.
import {IERC20} from "buildswithking-security/tokens/ERC20/interfaces/IERC20.sol";
import {KingablePausable} from "buildswithking-security/access/extensions/KingablePausable.sol";
import {VaultTypes} from "./Types/VaultTypes.sol";
import {Utils} from "./Utils.sol";
import {KingCheckAddressLib} from "buildswithking-security/access/utils/KingCheckAddressLib.sol";

interface IStrategyManager {
    // ======================================================== External Write Functions ============================================
    /// @notice Deposits `amount` into the active strategy.
    /// @param amount The amount of token to be deposited.
    function depositToActive(uint256 amount) external;

    /// @notice Withdraws `amount` from the active strategy back to the caller.
    /// @param amount The amount of token to be withdrawn from the strategy.
    function withdrawFromActive(uint256 amount) external;

    // ===================================================== External Read Function =================================================
    /// @notice Returns total deployed strategy funds.
    /// @return Total deployed strategy funds.
    function totalDeployed() external view returns (uint256);
}

contract VaultCore is Utils, VaultTypes, KingablePausable {
    // ======================================================= State Variables ======================================================
    /// @notice Records the token's contract address.
    IERC20 public immutable s_asset;

    /// @notice Records the strategy manager's contract address.
    IStrategyManager public s_strategyManager;

    // ===================================================== Constructor =============================================================
    /// @notice Sets the king, admin and asset's address at deployment.
    /// @dev KingAccessControlLite is KingablePausable's parent contract. KingCheckAddressLib internally checks for zero admin's address.
    /// @param _king The king's address.
    /// @param _admin The vault admin's address.
    /// @param _asset The asset's contract address.
    constructor(address _king, address _admin, address _asset) KingablePausable(_king) {
        // Call the internal Library `ensureNonZero` function.
        KingCheckAddressLib.ensureNonZero(_asset);

        // Assign the admin.
        s_vaultAdmin = _admin;

        // Call KingAccessControlLite internal `_grantRole` function.
        _grantRole(ADMIN_ROLE, _admin);

        // Assign the asset.
        s_asset = IERC20(_asset);
    }

    // =================================================== Internal Helper Functions =================================================
    /// @notice Converts assets to shares using `totalAssets()` so share price accounts for deployed funds when present.
    /// @param assets The assets to be converted to shares.
    /// @return mintedShares The converted shares.
    function _convertToShares(uint256 assets) internal view returns (uint256 mintedShares) {
        // Read the total shares.
        uint256 supply = s_totalShares;

        // Read the total assets.
        uint256 tAssets = totalAssets();

        // Return assets for the very first deposit. which indicates 1:1 ratio.
        if (supply == 0 || tAssets == 0) {
            return assets;
        }

        // mintedShares = assets * totalShares / totalAssets.
        unchecked {
            return mintedShares = (assets * supply) / tAssets;
        }
    }

    /// @notice Converts shares to assets using `totalAssets()`.
    /// @param shares The shares to be converted to assets.
    /// @return assets The converted assets.
    function _convertToAssets(uint256 shares) internal view returns (uint256 assets) {
        // Revert if the caller inputs zero as the shares.
        if (shares == 0) {
            revert ZeroSharesInput();
        }

        // Read the total assets.
        uint256 tAssets = totalAssets();

        // Read the total shares.
        uint256 supply = s_totalShares;

        // assets = totalAssets * shares / supply.
        unchecked {
            return assets = (tAssets * shares) / supply;
        }
    }

    /// @notice Withdraws the callers deposit.
    /// @dev Uses KingReentrancyGuard `nonReentrant` from KingClaimMistakenETH and `whenActive` modifier from KingablePausable.
    /// @param sharesAmount The caller's shares amount.
    /// @return assetsOut The caller's initial token deposit.
    function _withdraw(uint256 sharesAmount) internal nonReentrant whenActive returns (uint256 assetsOut) {
        // Revert if sharesAmount is equal to zero.
        if (sharesAmount == 0) {
            revert ZeroSharesInput();
        }

        // Read the caller's shares balance.
        uint256 userShares = s_shares[msg.sender];

        // Revert if the `sharesAmount` is greater than the caller's shares balance.
        if (sharesAmount > userShares) {
            revert InsufficientShares(userShares);
        }

        // Calculate the caller's asset to be returned.
        assetsOut = _convertToAssets(sharesAmount);

        // Burn the caller's `sharesAmount`.
        // Unchecked was used since underflow can't occur here.
        unchecked {
            s_totalShares -= sharesAmount;

            // Subtract sharesAmount from the caller's shares.
            s_shares[msg.sender] = userShares - sharesAmount;
        }

        /**
         * Ensure the vault has enough on-vault balance, if not,
         * the strategyManager should be able to fulfill by withdrawing from strategies.
         */
        // Read the vault's balance.
        uint256 vaultBalance = s_asset.balanceOf(address(this));

        // If the caller's amount is greater than the vault's balance, withdraw from the strategy.
        if (assetsOut > vaultBalance) {
            try s_strategyManager.withdrawFromActive(assetsOut - vaultBalance) {
                // Revert if strategy withdrawal fails.
            } catch {
                revert StrategyWithdrawalFailed(assetsOut, vaultBalance);
            }
        }

        // Call the internal `_safeTransfer` helper function and transfer the amount to the caller.
        _safeTransfer(s_asset, msg.sender, assetsOut);

        // Emit the event Withdrawn.
        emit Withdrawn(msg.sender, assetsOut, sharesAmount);
    }

    // =================================================== King's External Write Function ==========================================
    /// @notice Assigns the admin's role. Callable only by the king.
    /// @dev KingCheckAddressLib internally checks for zero address. Emits the event RoleRevoked & RoleGranted.
    /// @param _admin The admin's address.
    function assignAdmin(address _admin) external onlyKing {
        // Return if the address is the current admin's address.
        if (s_vaultAdmin == _admin) {
            return;
        }

        // Revoke the current admin's role.
        _revokeRole(ADMIN_ROLE, s_vaultAdmin);

        // Assign the new admin.
        s_vaultAdmin = _admin;

        // Call KingAccessControlLite internal `grantRole` function.
        _grantRole(ADMIN_ROLE, _admin);
    }

    // ==================================================== King and Admin's Write Function =========================================
    /// @notice Assigns the strategy manager's address. Callable only by the king and the admin.
    /// @dev `KingAccessControlLite` permits the king to perform same operation with any `account` assigned a role.
    /// @param _manager The manager's address.
    function assignStrategyManager(address _manager) external onlyRole(ADMIN_ROLE) {
        // Revert if `_manager` is the zero or this contract, or an EOA address.
        if (_manager == address(0) || _manager == address(this) || _manager.code.length == 0) {
            revert InvalidAddress(_manager);
        }

        // Return if the address is the current strategy manager's address.
        if (s_strategyManager == IStrategyManager(_manager)) {
            return;
        }

        // Read the old strategy manager's address.
        address oldManager = address(s_strategyManager);

        // Revert if the old manager still has deployed funds.
        if (oldManager != address(0)) {
            uint256 deployed = s_strategyManager.totalDeployed();
            if (deployed > 0) {
                revert MustWithdrawBeforeChange(deployed);
            }
        }

        // Assign the strategy manager.
        s_strategyManager = IStrategyManager(_manager);

        // Emit the event StrategyManagerAssigned.
        emit StrategyManagerAssigned(oldManager, _manager);
    }

    // ===================================================== Users External Write Functions ========================================
    /// @notice Deposits `amount` into the vault.
    /// @dev Uses KingReentrancyGuard `nonReentrant` from KingClaimMistakenETH and `whenActive` modifier from KingablePausable.
    /// @param amount The amount of the asset deposited into the vault.
    /// @return mintedShares The caller's minted shares.
    function deposit(uint256 amount)
        external
        validateAmount(amount)
        nonReentrant
        whenActive
        returns (uint256 mintedShares)
    {
        // Read the asset data and store in memory `asset`.
        IERC20 asset = s_asset;

        // Read the vault's balance before the deposit.
        uint256 balanceBefore = asset.balanceOf(address(this));

        /**
         * Call the internal `_safeTransferFrom` helper function
         *     and transfer the amount from the caller to the vault.
         */
        _safeTransferFrom(asset, msg.sender, address(this), amount);

        // Calculate the actual amount of token received.
        uint256 actualReceived = asset.balanceOf(address(this)) - balanceBefore;

        // Read the strategy manager's address.
        address manager = address(s_strategyManager);

        // Read the strategy's total deployed funds.
        uint256 deployed = manager == address(0) ? 0 : s_strategyManager.totalDeployed();

        // Assign the vault's total assets before by summing the vault balance before with the total deployed funds.
        uint256 tAssetsBefore = balanceBefore + deployed;

        /**
         *  If this is the first deposit (no existing shares or the total assets = 0),
         *  the depositor receives shares equal to the actual amount received.
         *
         */
        if (s_totalShares == 0 || tAssetsBefore == 0) {
            mintedShares = actualReceived;

            // Else `mintedShares` is equal to the converted shares of the actual amount of token received.
        } else {
            mintedShares = _convertToShares(actualReceived);
        }

        // Add the `mintedShares` to the `totalShares` and to the caller's `shares`.
        unchecked {
            s_totalShares += mintedShares;
            s_shares[msg.sender] += mintedShares;
        }

        // Deposit funds into the active strategy if strategy manager is not the zero address.
        if (manager != address(0)) {
            asset.approve(manager, 0);
            asset.approve(manager, actualReceived);
            s_strategyManager.depositToActive(actualReceived);
        }

        // Emit the event Deposited.
        emit Deposited(msg.sender, actualReceived, mintedShares);
    }

    /// @notice Withdraws the callers deposit.
    /// @param sharesAmount The caller's shares amount.
    /// @return assetsOut The caller's token deposit.
    function withdraw(uint256 sharesAmount) external whenActive returns (uint256 assetsOut) {
        // Assign `assetsOut` and call the internal `_withdraw` helper function.
        assetsOut = _withdraw(sharesAmount);
    }

    /// @notice Withdraws the callers entire balance.
    /// @return assetsOut The caller's entire balance.
    function withdrawAll() external whenActive returns (uint256 assetsOut) {
        // Read the caller's shares balance.
        uint256 sharesAmount = s_shares[msg.sender];

        // Assign `assetsOut` and call `_withdraw` internal helper function.
        assetsOut = _withdraw(sharesAmount);
    }

    // =================================================== Public Read Function ===================================================
    /// @notice Returns the total assets controlled by the vault (vaultBalance + deployed).
    /// @return The total assets controlled by the vault.
    function totalAssets() public view returns (uint256) {
        // Read the vault's balance.
        uint256 vaultBalance = s_asset.balanceOf(address(this));

        /**
         *  Read the totalDeployed.
         *  If the strategyManager is equal to address zero, totalDeployed is equal to zero.
         *  Else Read the totalDeployed, since the strategyManager isn't the zero address.
         */
        uint256 deployed = address(s_strategyManager) == address(0) ? 0 : s_strategyManager.totalDeployed();
        return vaultBalance + deployed;
    }
}
