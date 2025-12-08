// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

/// @title StrategyTypes - Types contract for Aave and Compound's Mock Strategies.
/// @author Michealking (@BuildsWithKing).
/**
 * @notice Created on the 24th of Nov, 2025.
 *
 *  @dev  This contract handles strategies state variables and events.
 */
abstract contract StrategyTypes {
    // =================================== State Variables ====================================
    /// @notice Records the token's name for strategies (Aave and Compound).
    string internal s_name;

    /// @notice Records the total assets for strategies (Aave and Compound).
    uint256 internal s_totalAssets;

    /// @notice Records the apr scaled. APR * 1e18 (e.g 0.05e18 for 5%).
    uint256 internal s_aprScaled;

    // ====================================== Mapping =========================================
    /// @notice Maps caller's address to the amount deposited.
    /// @dev Maps caller => amount deposited.
    mapping(address => uint256) public totalDeposited;

    // ====================================== Events ==========================================
    /// @notice Emitted once the strategy manager deposits token into the strategy.
    /// @param manager The strategy manager's (depositor) address.
    /// @param amount The amount of token deposited.
    event Deposited(address indexed manager, uint256 amount);

    /// @notice Emitted once the strategy manager withdraws token from the strategy.
    /// @param manager The strategy manager's address.
    /// @param to The receiver's address.
    /// @param amount The amount withdrawn.
    event Withdrawn(address indexed manager, address indexed to, uint256 amount);

    /// @notice Emitted once the strategy manager sets the APR.
    /// @param manager The strategy manager's address.
    /// @param newAprScaled The new Apr that was set.
    event APRSet(address indexed manager, uint256 newAprScaled);
}
