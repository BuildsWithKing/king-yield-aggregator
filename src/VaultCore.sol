// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

/// @title  VaultCore - Core Logic for KingYieldAggregator.
/// @author Michealking (@BuildsWithKing).
/**
 * @notice Created on the 24th of Nov, 2025.
 *
 * @dev     This contracts handles users deposits, withdrawals and shares accounting.
 *
 *          Shares reflect both on-vault and deployed assets (if a `strategyManager` is set).
 *
 *          Inherits `InvalidAddress` custom error from KingClaimMistakenETH.
 */

/// @notice Imports the asset, strategy manager's interface, pause module, Types, shared utilities contract and non-zero address library.
import {IERC20} from "buildswithking-security/tokens/ERC20/interfaces/IERC20.sol";
import {IStrategyManagerVault} from "./interfaces/IStrategyManagerVault.sol";
import {KingablePausable} from "buildswithking-security/access/extensions/KingablePausable.sol";
import {VaultTypes} from "./types/VaultTypes.sol";
import {Utils} from "./Utils.sol";
import {KingCheckAddressLib} from "buildswithking-security/access/utils/KingCheckAddressLib.sol";

interface IERC20Metadata {
    // ==================== External Read Functions ===================
    /// @notice Returns the token's decimal.
    /// @return The token's decimal.
    function decimals() external view returns (uint8);
}

contract VaultCore is Utils, VaultTypes, KingablePausable {
    // ======================================================= State Variables ======================================================
    /// @notice Records the token's contract address.
    IERC20 public immutable i_asset;

    /// @notice Records the strategy manager's contract address.
    IStrategyManagerVault public s_strategyManager;

    /// @notice Records the token's minimum first deposit amount.
    uint256 public immutable i_minimumFirstDeposit;

    /// @notice Records the minimum liquidity. 
    uint256 private immutable i_minimumLiquidity;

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
        i_asset = IERC20(_asset);

        // Calculate the token's minimum based on decimals.
        uint8 decimals = IERC20Metadata(_asset).decimals();

        // Assign the token minimum first deposit.
        i_minimumFirstDeposit = 10 ** decimals; // 1 full token.

        // Assign the contract's minimum liquidity based on the token's decimals. 
        i_minimumLiquidity = 10 ** decimals;
    }

    // =================================================== Internal Helper Function =================================================
    /// @notice Allows the caller to withdraw their deposited tokens.
    /// @dev Uses KingReentrancyGuard `nonReentrant` from KingClaimMistakenETH and `whenActive` modifier from KingablePausable.
    /// @param sharesAmount The caller's shares amount.
    /// @return assetsOut Amount of tokens withdrawn to the caller.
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
        assetsOut = convertToAssets(sharesAmount);

        // Burn the caller's `sharesAmount`.
        // Unchecked was used since underflow can't occur here.
        unchecked {
            s_totalShares -= sharesAmount;

            // Subtract sharesAmount from the caller's shares.
            s_shares[msg.sender] = userShares - sharesAmount;
        }

        /**
         * Ensure the vault has enough balance, if not,
         * the strategyManager should be able to fulfill by withdrawing from strategies.
         */
        // Read the vault's balance.
        uint256 vaultBalance = i_asset.balanceOf(address(this));

        // If the caller's amount is greater than the vault's balance, withdraw from the strategy.
        if (assetsOut > vaultBalance) {
            try s_strategyManager.withdrawFromActive(assetsOut - vaultBalance) {
                // Revert if strategy withdrawal fails.
            } catch {
                revert StrategyWithdrawalFailed(assetsOut, vaultBalance);
            }
        }

        // Call the internal `_safeTransfer` helper function and transfer the amount to the caller.
        _safeTransfer(i_asset, msg.sender, assetsOut);

        // Emit the event Withdrawn.
        emit Withdrawn(msg.sender, assetsOut, sharesAmount);
    }

    // =================================================== King's External Write Function ==========================================
    /// @notice Assigns the admin. Callable only by the king.
    /// @dev KingCheckAddressLib internally checks for zero address. Emits the event RoleRevoked & RoleGranted.
    /// @param _admin The admin's address.
    function assignAdmin(address _admin) external onlyKing {
        // Exit if the address is the current admin's address.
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

    // ==================================================== King or Admin's Write Function =========================================
    /// @notice Assigns the strategy manager's address. Callable only by the king or the admin.
    /// @dev `KingAccessControlLite` permits the king to perform same operation with any `account` assigned a role.
    /// @param _manager The manager's address.
    function assignStrategyManager(address _manager) external onlyRole(ADMIN_ROLE) {
        // Revert if `_manager` is the zero or this contract, or an EOA address.
        if (_manager == address(0) || _manager == address(this) || _manager.code.length == 0) {
            revert InvalidAddress(_manager);
        }

        // Exit if the address is the current strategy manager's address.
        if (address(s_strategyManager) == address(IStrategyManagerVault(_manager))) {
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
        s_strategyManager = IStrategyManagerVault(_manager);

        // Emit the event StrategyManagerAssigned.
        emit StrategyManagerAssigned(oldManager, _manager);
    }

    // ===================================================== Users External Write Functions ========================================
    /// @notice Deposits `amount` into the vault.
    /// @dev Uses KingReentrancyGuard `nonReentrant` from KingClaimMistakenETH and `whenActive` modifier from KingablePausable.
    /// @param amount The amount of the asset to be deposited into the vault.
    /// @return mintedShares The caller's minted shares.
    function deposit(uint256 amount)
        external
        nonReentrant
        whenActive
        validateAmount(amount)
        returns (uint256 mintedShares)
    {
        // Read the asset data and store in a memory `asset`.
        IERC20 asset = i_asset;

        // Read the vault's balance before the deposit.
        uint256 balanceBefore = asset.balanceOf(address(this));

        /**
         * Call the internal `_safeTransferFrom` helper function
         *     and transfer the amount from the caller to the vault.
         */
        _safeTransferFrom(asset, msg.sender, address(this), amount);

        // Calculate the actual amount of token received (fee-on-transfer safe).
        uint256 actualReceived = asset.balanceOf(address(this)) - balanceBefore;

        // Read the strategy manager's address.
        address manager = address(s_strategyManager);

        /*  Reads the strategy's total deployed funds.
            Returns zero if the manager is the zero address,
            otherwise returns the manager's total deployed funds.
        */
        uint256 deployed = manager == address(0) ? 0 : s_strategyManager.totalDeployed();

        // Assign the vault's total assets before by summing the vault balance before with the total deployed funds.
        uint256 tAssetsBefore = balanceBefore + deployed;

        // Read the total shares before.
        uint256 totalSharesBefore = s_totalShares;

        /**
         *  If this is the first deposit (no existing shares or the total assets is equal to 0),
         *  the depositor receives shares balance substracted by the minimum liquidity. 
         *
         */
        if (totalSharesBefore == 0 || tAssetsBefore == 0) {
            // Revert if the actual amount received is less than the minimum first deposit.
            if (actualReceived < i_minimumFirstDeposit ) {
                revert MinimumDepositNotMet(actualReceived, i_minimumFirstDeposit);
            }
            
            // Mint locked shares to the vault itself, add to total shares and mint remaining shares to the first depositor. 
            unchecked {
                s_shares[address(this)] = i_minimumLiquidity;
                s_totalShares = i_minimumLiquidity;

                mintedShares = actualReceived - i_minimumLiquidity;
            }

            // Else `mintedShares` is equal to actual received multiplied by total shares before divided by total asset before.
        } else {
            mintedShares = (actualReceived * totalSharesBefore) / tAssetsBefore;
        }

        // Mint shares to the caller. 
        unchecked {
            s_totalShares += mintedShares;
            s_shares[msg.sender] += mintedShares;
        }

        // Deposit funds into the active strategy if strategy manager is not the zero address.
        if (manager != address(0)) {
            asset.approve(manager, actualReceived);
            s_strategyManager.depositToActive(actualReceived);
            asset.approve(manager, 0);
        }

        // Emit the event Deposited.
        emit Deposited(msg.sender, actualReceived, mintedShares);
    }

    /// @notice Allows the caller to withdraw their deposited tokens.
    /// @param sharesAmount The caller's shares amount.
    /// @return assetsOut Amount of tokens withdrawn to the caller.
    function withdraw(uint256 sharesAmount) external whenActive returns (uint256 assetsOut) {
        // Assign `assetsOut` and call the internal `_withdraw` helper function.
        assetsOut = _withdraw(sharesAmount);
    }

    /// @notice Allows the caller to withdraw their entire deposited tokens.
    /// @return assetsOut The caller's entire balance.
    function withdrawAll() external whenActive returns (uint256 assetsOut) {
        // Read the caller's shares balance.
        uint256 sharesAmount = s_shares[msg.sender];

        // Assign `assetsOut` and call the internal `_withdraw` helper function.
        assetsOut = _withdraw(sharesAmount);
    }

    // =================================================== Public Read Functions ===================================================
    /// @notice Converts shares to assets using `totalAssets()`.
    /// @param shares The shares to be converted to assets.
    /// @return assets The converted assets.
    function convertToAssets(uint256 shares) public view returns (uint256 assets) {
        // Revert if the caller inputs zero as the shares.
        if (shares == 0) {
            revert ZeroSharesInput();
        }

        // Read the total assets.
        uint256 tAssets = totalAssets();

        // Read the total shares.
        uint256 supply = s_totalShares;

        // Revert if the total shares is equal to zero.
        if (supply == 0) {
            revert ZeroTotalShares();
        }

        // assets = totalAssets * shares / supply.
        unchecked {
            return assets = (tAssets * shares) / supply;
        }
    }

    /// @notice Returns the total assets controlled by the vault (vaultBalance + deployed).
    /// @return The total assets controlled by the vault.
    function totalAssets() public view returns (uint256) {
        // Read the vault's balance.
        uint256 vaultBalance = i_asset.balanceOf(address(this));

        /*  Reads the strategy's total deployed funds.
            Returns zero if the manager is the zero address,
            otherwise returns the manager's total deployed funds.
        */
        uint256 deployed = address(s_strategyManager) == address(0) ? 0 : s_strategyManager.totalDeployed();
        return vaultBalance + deployed;
    }
}
