// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

/// @title BadStrategyMock - Mock contract for a bad strategy.
/// @author Michealking (@BuildsWithKing).
/// @notice Created on the 17th of Dec, 2025.

import {IStrategy} from "../src/interfaces/IStrategy.sol";
import {IERC20} from "buildswithking-security/tokens/ERC20/interfaces/IERC20.sol";
import {Utils} from "../src/Utils.sol";

contract BadStrategyMock is IStrategy, Utils {
    // ============================================= State Variable ===============================
    /// @notice Records the token's contract address.
    IERC20 public s_asset;

    /// @notice Records the strategy's total assets.
    uint256 internal s_totalAssets;

    // ============================================ Constructor ===================================
    /// @notice Assign the asset at deployment.
    /// @param _asset The asset's address.
    constructor(IERC20 _asset) {
        // Assign asset.
        s_asset = _asset;
    }

    // ==================================================== External Write Functions =============
    /// @notice Deposits `amount` into the strategy.
    /// @param amount The `amount` to be deposited.
    function deposit(uint256 amount) external override {
        /**
         * Call the internal `_safeTransferFrom` helper function
         *     and transfer the amount from the caller to the strategy.
         */
        _safeTransferFrom(s_asset, msg.sender, address(this), amount);

        // Increment the strategy's total assets.
        unchecked {
            s_totalAssets += amount;
        }
    }

    /// @notice Withdraws `amount` to the receiver's address.
    /// @dev Divides callers amount by 2 which is bad.
    /// @param to The receiver's address.
    /// @param amount The `amount` to be withdrawn.
    /// @return The actual withdrawn amount.
    function withdrawTo(address to, uint256 amount) external returns (uint256) {
        // Divide the amount by two and transfer withdrawn to the caller.
        uint256 withdrawn = amount / 2;

        // Deduct from total assets
        unchecked {
            s_totalAssets -= withdrawn;
        }

        // Transfer only half
        _safeTransfer(s_asset, to, withdrawn);

        return withdrawn;
    }

    /// @notice Withdraws the caller's entire balance.
    /// @param to The receiver's address.
    /// @return The caller's entire balance.
    function withdrawAllTo(address to) external override returns (uint256) {
        // Read the strategy's total asset.
        uint256 toWithdraw = s_totalAssets;

        // Reset totalAsset to zero.
        s_totalAssets = 0;

        // Call the internal `_safeTransfer` helper function and transfer `toWithdraw` to the receiver's address.
        _safeTransfer(s_asset, to, toWithdraw);

        return toWithdraw;
    }

    // ==================================================== External Read Functions ====================================
    /// @notice Returns the total assets currently managed by the strategy.
    /// @return The total assets managed by the strategy.
    function totalAssets() external view override returns (uint256) {
        return s_totalAssets;
    }

    /// @notice Returns the current APR (scaled by 1e18) as reported by the strategy.
    /// @return The current APR reported by the strategy.
    function currentAPR() external pure override returns (uint256) {
        return 100e16;
    }

    /// @notice Returns the strategy's name.
    /// @return The strategy's name.
    function name() external pure override returns (string memory) {
        return "BadStrategyMock";
    }
}
