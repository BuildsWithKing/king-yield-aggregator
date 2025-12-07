# King Yield Aggregator (KYA)

King Yield Aggregator (KYA) is a modular, role-secured yield vault designed to automatically deploy user deposits into external strategies to earn optimized yield.  
It follows a clean separation of concerns across vault logic, strategy management, access control, and safety modules.

## Features

- **Automated Yield Deployment**: Deposits can be routed through a Strategy Manager into yield strategies (e.g., Aave, Compound).
- **Share-Based Accounting**: Users receive vault shares representing their proportional ownership of total assets (on-vault + deployed).
- **Modular Architecture**: Vault, Strategy Manager, and Strategy contracts are separated for extensibility and composability.
- **Secure Access Control**: Powered by the custom Kingable access control suite with pausing, roles, and non-zero address checks.
- **Safe Withdrawals**: Withdrawals pull liquidity from on-vault balance and fallback to strategy withdrawal when needed.
- **Upgradeable Strategies**: Strategy Manager can switch strategies without affecting user deposits or share balances.

## Folder Structure
```
src
├── Rebalancer.sol              <-- Coordinate strategy switching & rebalancing
├── StrategyManager.sol         <-- Manages strategies, APR updates, lifecycle
├── Types                       <-- Storage & events for each module
│   ├── ManagerTypes.sol        <-- Strategy list, activeStrategyId, etc.
│   ├── StrategyTypes.sol       <-- Strategy storage (APR, assets, etc.)
│   └── VaultTypes.sol          <-- Shares, admin, vault metadata
├── Utils.sol                   <-- Custom errors + modifiers (validateAmount)
├── VaultCore.sol               <-- Main user-facing vault (deposit/withdraw logic)
├── interfaces
│   └── IStrategy.sol           <-- Standard interface for all strategies
└── mocks                       <-- Aave & Compound mock strategies for testing
    ├── AaveStrategyMock.sol
    └── CompoundStrategyMock.sol
```

## Status

This repository is actively under development as part of a DeFi protocol build.  
Code is being pushed progressively while modules, integrations, and tests are still being refined.

## License

MIT License.