// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

/// @title AaveStrategyMock - Aave Strategy mock contract for KingYieldAggregator.
/// @author Michealking (@BuildsWithKing).
/**
 * @notice Created on the 2nd of Dec, 2025.
 *
 * @dev     Simple mock strategy that deposits, simulate yields via an accure() function, reports totalAssets(),
 *          and a configurable APR (for testing rebalancing).
 */

/// @notice Imports the asset, pause module, strategy interface, types contract and shared utilities.
import {IERC20} from "buildswithking-security/tokens/ERC20/interfaces/IERC20.sol";
import {KingPausable} from "buildswithking-security/access/extensions/KingPausable.sol";
import {IStrategy} from "../interfaces/IStrategy.sol";
import {StrategyTypes} from "../types/StrategyTypes.sol";
import {Utils} from "../Utils.sol";

contract AaveStrategyMock is StrategyTypes, IStrategy, Utils, KingPausable {
    // ======================================================= State Variables ======================================================
    /// @notice Records the token's contract address.
    IERC20 public immutable s_asset;

    /// @notice Records the withdrawal reverts state.
    bool public shouldRevertWithdraw;

    // ====================================================== Constructor ===========================================================
    /// @notice Sets the king, asset's address, token's name and apr scaled at deployment.
    /// @dev Sets the contract deployer as the king.
    /// @param _asset The token's contract address.
    /// @param _aprScaled The strategy's APR scaled.
    /// @param _manager The strategy manager's address. 
    constructor(address _asset, uint256 _aprScaled, address _manager) KingPausable(msg.sender) {
        // Assign asset.
        s_asset = IERC20(_asset);

        // Assign the strategy's apr scaled.
        s_aprScaled = _aprScaled;

        // Assign the token's name.
        s_name = "AAVE";

        // Assign the strategy manager. 
        i_strategyManager = _manager;

        // Emit the event APRSet.
        emit APRSet(msg.sender, 0, _aprScaled);
    }

    // ===================================================== Modifier =====================================================================
    /// @notice Ensures only the strategy manager and king can call. 
    /// @dev Restricts access to only the manager's and the king.
    modifier onlyManagerOrKing() {
        if(msg.sender != i_strategyManager && msg.sender != s_king) {
            revert UnauthorizedAccess(msg.sender);
        }
        _;
    }

    // ================================================= King and Manager's External Write Functions =================================================
    /// @notice Deposits token to the strategy.
    /// @param amount The amount of token deposited.
    function deposit(uint256 amount) external override nonReentrant validateAmount(amount) whenActive {
        /**
         * Call the internal `_safeTransferFrom` helper function
         *     and transfer the amount from the caller to the strategy.
         */
        _safeTransferFrom(s_asset, msg.sender, address(this), amount);

        // Increment the strategy's total assets.
        unchecked {
            s_totalAssets += amount;
        }

        // Emit the event Deposited.
        emit Deposited(msg.sender, amount);
    }
    
    /// @notice Withdraws `amount` to the receiver's address.
    /// @param to The receiver's address.
    /// @param amount The `amount` to be withdrawn.
    /// @return The actual withdrawn amount.
    function withdrawTo(address to, uint256 amount) external override nonReentrant onlyManagerOrKing whenActive returns (uint256) {
        // Read the strategy's total asset.
        uint256 assets = s_totalAssets;

        /**
         * If amount is less than or equal total assets, withdrawn is equal amount,
         * if amount is greater than total assets, withdrawn is equal total assets.
         *
         */
        uint256 withdrawn = amount <= assets ? amount : assets;

        // Revert if strategy withdrawal revert status is true.
        if (shouldRevertWithdraw) {
            revert StrategyWithdrawalFailed(amount, assets);
        }

        // Deduct `withdrawn` from the total assets.
        unchecked {
            s_totalAssets -= withdrawn;
        }

        // Call the internal `_safeTransfer` helper function and transfer `withdrawn` to the receiver's address.
        _safeTransfer(s_asset, to, withdrawn);

        // Emit the event Withdrawn.
        emit Withdrawn(msg.sender, to, withdrawn);

        return withdrawn;
    }

    /// @notice Withdraws the caller's entire balance.
    /// @param to The receiver's address.
    /// @return The caller's entire balance.
    function withdrawAllTo(address to) external override nonReentrant onlyManagerOrKing whenActive returns (uint256) {
        // Read the strategy's total asset.
        uint256 toWithdraw = s_totalAssets;

        // Reset totalAsset to zero.
        s_totalAssets = 0;

        // Call the internal `_safeTransfer` helper function and transfer `toWithdraw` to the receiver's address.
        _safeTransfer(s_asset, to, toWithdraw);

        // Emit the event Withdrawn.
        emit Withdrawn(msg.sender, to, toWithdraw);

        return toWithdraw;
    }

    // ========================================================= King External Write Functions ===========================================
    /// @notice Helper for tests to simulate yield accumulation into the strategy. Callable only by the King.
    /// @param amount The amount to be transferred.
    function accrue(uint256 amount) external onlyKing {
        // For testing only: mint/send tokens into this contract to simulate yield.
        _safeTransferFrom(s_asset, msg.sender, address(this), amount);

        // Add amount to the strategy's total assets.
        unchecked {
            s_totalAssets += amount;
        }

        // Emit the event Accrued.
        emit Accrued(amount, msg.sender);
    }

    /// @notice Sets the strategy's APR. Callable only by the King.
    /// @param _aprScaled The apr to be set.
    function setAPR(uint256 _aprScaled) external onlyKing {
        // Read the old apr.
        uint256 oldAPR = s_aprScaled;

        // Assign new APR.
        s_aprScaled = _aprScaled;

        // Emit the event APRSet.
        emit APRSet(msg.sender, oldAPR, _aprScaled);
    }

    /// @notice Sets the withdrawal revert value. Callable only by the King.
    /// @param value true || false.
    function setShouldRevertWithdraw(bool value) external onlyKing {
        // Set withdrawal revert status to value.
        shouldRevertWithdraw = value;
    }

    // =========================================================== External Read Functions ==============================================
    /// @notice Returns the total assets currently managed by the strategy.
    /// @return The total assets managed by the strategy.
    function totalAssets() external view override returns (uint256) {
        return s_totalAssets;
    }

    /// @notice Returns the current APR (scaled by 1e18) as reported by the strategy.
    /// @return The current APR reported by the strategy.
    function currentAPR() external view override returns (uint256) {
        return s_aprScaled;
    }

    /// @notice Returns the strategy's name.
    /// @return The strategy's name.
    function name() external view returns (string memory) {
        return s_name;
    }
}