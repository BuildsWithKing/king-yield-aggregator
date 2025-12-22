# King Yield Aggregator - Core Concepts

This document explains the fundamental concepts behind KYA. Read this **before** diving into deployment.

---

## Table of Contents
- [What is KYA?](#what-is-kya)
- [Core Concepts](#core-concepts)
  - [1. Shares vs Assets](#1-shares-vs-assets)
  - [2. The Three-Contract System](#2-the-three-contract-system)
  - [3. Role-Based Access Control](#3-role-based-access-control)
  - [4. Strategy Lifecycle](#4-strategy-lifecycle)
  - [5. Yield Distribution](#5-yield-distribution)
- [How Money Flows](#how-money-flows)
- [Common Questions](#common-questions)

---

## What is KYA?

King Yield Aggregator is a **yield-optimizing vault** that:
1. Accepts user deposits (ERC20 tokens)
2. Routes those funds to the highest-yielding DeFi protocol (Aave, Compound, etc.)
3. Automatically tracks each user's proportional share of total assets
4. Allows users to withdraw their original deposit + earned yield

**Think of it like a bank account that automatically moves your money to the highest interest rate.**

---

## Core Concepts

### 1. Shares vs Assets

**The Problem:** If we just tracked "how many tokens each user deposited," we couldn't fairly distribute yield.

**Example Without Shares:**
- Alice deposits 1000 tokens
- Vault earns 100 tokens yield
- Bob deposits 1000 tokens
- How much should Bob get when he withdraws? 1000 or 1050?

**The Solution: Share-Based Accounting**

When you deposit:
```
shares_minted = (your_deposit * total_shares) / total_assets
```

When you withdraw:
```
assets_returned = (your_shares * total_assets) / total_shares
```

**Example With Shares:**
```
1. Alice deposits 1000 tokens → Receives 1000 shares
   Total: 1000 assets, 1000 shares (1:1 ratio)

2. Vault earns 100 tokens yield
   Total: 1100 assets, 1000 shares (1.1:1 ratio)

3. Bob deposits 1000 tokens → Receives ~909 shares
   Total: 2100 assets, 1909 shares (still 1.1:1 ratio)

4. Alice withdraws her 1000 shares → Receives ~1100 tokens
   Total: 1000 assets, 909 shares

5. Bob withdraws his 909 shares → Receives ~1000 tokens
   Both users got their fair share of the yield!
```

**Key Insight:** Share price increases as yield accrues. Early depositors don't get diluted by later depositors.

---

### 2. The Three-Contract System

KYA separates concerns into three contracts:

#### **VaultCore** (The Bank Teller)
- **Responsibility:** Handle user deposits and withdrawals
- **Holds:** User shares, vault token balance
- **Calls:** StrategyManager when it needs funds

**Why separate?** Users only interact with VaultCore. If we need to upgrade strategy logic, we don't touch user-facing code.

#### **StrategyManager** (The Investment Advisor)
- **Responsibility:** Manage which strategies are active, deploy/withdraw funds
- **Holds:** List of approved strategies, active strategy ID
- **Calls:** Individual strategy contracts

**Why separate?** We can add new strategies or switch between them without redeploying the vault.

#### **Rebalancer** (The Market Monitor)
- **Responsibility:** Watch APRs across strategies, trigger fund movements
- **Holds:** Rebalance thresholds, cooldown timers
- **Calls:** StrategyManager to move funds

**Why separate?** Rebalancing logic is complex and might need updates. Keep it isolated.

---

### 3. Role-Based Access Control

KYA has two admin roles with different permissions:

#### **King (Super Admin)**
Powers:
- ✅ Assign/change the Admin
- ✅ Add/remove strategies
- ✅ Set active strategy
- ✅ Assign StrategyManager to VaultCore

**Use Case:** Protocol owner.

#### **Admin (Operational)**
Powers:
- ✅ Add/remove strategies
- ✅ Set active strategy
- ✅ Assign StrategyManager to VaultCore
- ✅ Add Rebalancer
- ❌ Cannot change King or Admin

**Use Case:** Day-to-day operator, can react to market conditions quickly

#### **Why Two Roles?**
- **Security:** King can be offline in cold storage
- **Speed:** Admin can respond to opportunities without King
- **Safety:** If Admin key is compromised, King can revoke it

---

### 4. Strategy Lifecycle

A strategy goes through these states:

```
┌─────────────┐
│   Added     │ ← King/Admin adds strategy address
└──────┬──────┘
       │
       ▼
┌─────────────┐
│   Active    │ ← King/Admin sets it as active strategy
└──────┬──────┘
       │
       ▼
┌─────────────┐
│  Deployed   │ ← Vault funds are sent to strategy
└──────┬──────┘
       │
       ▼
┌─────────────┐
│  Inactive   │ ← King/Admin switches to different strategy
└──────┬──────┘
       │
       ▼
┌─────────────┐
│  Removed    │ ← King/Admin removes (must have 0 balance)
└─────────────┘
```

**Key Rules:**
1. Only ONE strategy can be active at a time
2. You cannot remove a strategy that still holds funds
3. Switching strategies doesn't require withdrawing first (funds stay deployed until user withdraws)

---

### 5. Yield Distribution

**How does yield get to users?**

```
1. User deposits 1000 tokens
   → VaultCore mints shares
   → StrategyManager deploys to active strategy
   
2. Strategy earns yield (e.g., 10% = 100 tokens)
   → Strategy now holds 1100 tokens
   → User's shares still = 1000
   → But share VALUE increased
   
3. User withdraws
   → VaultCore calculates: (1000 shares × 1100 total_assets) / 1000 total_shares = 1100 tokens
   → VaultCore pulls 1100 from strategy
   → User receives 1100 tokens
```

**Key Insight:** Yield is NOT distributed on a schedule. It's calculated at withdrawal time based on share price.

---

## How Money Flows

### **Deposit Flow:**
```
User → approve() token → VaultCore
  ↓
VaultCore → transferFrom() token from user
  ↓
VaultCore → mint shares to user
  ↓
VaultCore → call StrategyManager.depositToActive()
  ↓
StrategyManager → send tokens to active strategy
  ↓
Strategy → deposit into underlying protocol (Aave/Compound)
```

### **Withdrawal Flow:**
```
User → call withdraw(shares) on VaultCore
  ↓
VaultCore → calculate assets = (shares × totalAssets) / totalShares
  ↓
VaultCore → check vault token balance
  ↓
If balance < assets:
  VaultCore → call StrategyManager.withdrawFromActive(assets - balance)
  ↓
  StrategyManager → call strategy.withdrawTo(address(this), amount);
  ↓
  Strategy → withdraw from underlying protocol
  ↓
  Strategy → send tokens to StrategyManager
  ↓
  StrategyManager → send tokens to VaultCore
  ↓
VaultCore → burn user's shares
  ↓
VaultCore → transfer assets to user
```

### **Rebalance Flow:**
```
Rebalancer → check all strategy APRs
  ↓
If APR difference > threshold:
  Rebalancer → call StrategyManager.rebalanceFromTo()
  ↓
  StrategyManager → withdraw from current strategy
  ↓
  StrategyManager → deploy to new strategy
  ↓
  StrategyManager → set new active strategy
```

---

## Common Questions

### **Q: What happens if a strategy gets hacked?**
A: Currently, user funds in that strategy are at risk.

### **Q: Can I lose money?**
A: Yes, through:
- Strategy smart contract bugs
- Underlying protocol exploits
- Impermanent loss (if strategy involves LPs)
- Gas costs exceeding yield (for small deposits)

### **Q: Why can't I withdraw more than I deposited if there's yield?**
A: You can! Your shares represent a % of total assets (deposit + yield). When you withdraw, you get your proportional share of everything.

### **Q: What if the vault has no balance and the strategy fails to withdraw?**
A: The transaction reverts with `StrategyWithdrawalFailed`. Admin must investigate and potentially switch strategies.

### **Q: Can the King or Admin steal my funds?**
A: No. The King or Admin can:
- Change which strategy is active
- Add/remove strategies
But they CANNOT:
- Transfer tokens directly
- Mint shares to themselves
- Bypass withdrawal logic

### **Q: What's the difference between `withdraw()` and `withdrawAll()`?**
- `withdraw(shares)`: Burn specific number of shares, receive proportional assets
- `withdrawAll()`: Convenience function that withdraws ALL your shares at once

### **Q: How do I know which strategy is active?**
Call `StrategyManager.s_activeStrategyId()` or `StrategyManager.s_strategies(id)`.

### **Q: Can I deposit directly to a strategy?**
No. All deposits must go through VaultCore to ensure proper share accounting.

---

## Next Steps

Now that you understand the concepts, you can:
1. Read [ARCHITECTURE.md](./ARCHITECTURE.md) for technical details
2. Follow [USAGE.md](./USAGE.md) for deployment steps
3. Review [SECURITY.md](./SECURITY.md) for risk assessment

---

**Remember:** KYA is a learning project with 100% test coverage, but it has NOT been audited. Do not use with real funds on mainnet.