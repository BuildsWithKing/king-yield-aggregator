# King Yield Aggregator – Remix Walkthrough

⚠️ These steps use mock strategies and tokens for demonstration only.

This guide demonstrates how to deploy and interact with KYA locally using Remix and mock strategies.

- King: Super-admin (deployment authority)
- Admin: Operational role
- User: Depositor

## Usage

### Step 1: Clone repo on [Remix](https://remix.ethereum.org/)

Click on `Import files with HTTPS` and paste:
```
https://github.com/BuildsWithKing/king-yield-aggregator
```

### Step 2: Deploy the mock token contract on the test with the king's address. 
Example:
```
0x5B38Da6a701c568545dCfcB03FcB875f56beddC4
```

### Step 3: Transfer tokens to user addresses
```
transfer(0x4B20993Bc481177ec7E8f571ceCaE8A9e22C02db, 10000);
```

### Step 4: Deploy `VaultCore` contract with King address, Admin address, and asset token address
Example:
```
0x5B38Da6a701c568545dCfcB03FcB875f56beddC4, 0xAb8483F64d9C6d1EcF9b849Ae677dD3315835cb2, tokenContractAddress
```

### Step 5: Deploy `StrategyManager` contract with King, Admin, asset token, and VaultCore addresses
Example:
```
0x5B38Da6a701c568545dCfcB03FcB875f56beddC4, 0xAb8483F64d9C6d1EcF9b849Ae677dD3315835cb2, tokenContractAddress, vaultCoreAddress
```

### Step 6: Deploy strategy mocks (AaveStrategyMock, CompoundStrategyMock)
```
// Deploy AaveStrategyMock
AaveStrategyMock(tokenContractAddress, 100);

// Deploy CompoundStrategyMock
CompoundStrategyMock(tokenContractAddress, 200);
```

### Step 7: Add strategies to StrategyManager and set active strategy
```
// Add strategies (as King or Admin)
addStrategy(aaveStrategyAddress);
addStrategy(compoundStrategyAddress);

// Set active strategy (strategyId starts at 1)
setActiveStrategy(1); // Activates Aave strategy
```

### Step 8: Go to the mock token contract and approve VaultCore to spend tokens on your behalf
```
approve(vaultCoreAddress, 1000);
```

### Step 9: Deposit tokens to the vault
```
deposit(1000);
```

### Step 10: Withdraw tokens from the vault (with yield if applicable)
```
// Partial withdrawal
withdraw(500);

// Full withdrawal
withdrawAll();
```

### Step 11: Admin/King vault management actions
```
// Assign strategy manager to vault (Admin or King)
assignStrategyManager(strategyManagerAddress);

// Assign new admin (King only)
assignAdmin(0x4B20993Bc481177ec7E8f571ceCaE8A9e22C02db);

// Remove strategy (King or Admin, must have zero balance)
removeStrategy(strategyAddress);

// Add rebalancer (King or Admin)
addRebalancer(rebalancerAddress);

// Trigger rebalance (Rebalancer contract)
rebalance();

// View total assets
totalAssets();

// View user shares
s_shares(userAddress);