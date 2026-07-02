# Arventis Staking Protocol

The official, production-grade time-locked staking smart contract developed by Arventis Labs. Built with a deep focus on security, gas optimization, and emergency mitigation.

> Guiding Principle: Secure by Practice.

---

## 🚀 Architectural Breakthroughs

Unlike standard, vulnerable staking templates found online, this protocol implements advanced DeFi patterns to prevent common vectors:

1. Decoupled Liquidity Architecture: Separation of the withdraw (principal) and claimRewards (yield) mechanics. If the reward pool is ever depleted, users can still rescue their initial staked principal without transactions reverting.
2. Dynamic Incentivization: Eliminates hardcoded APY constants. The contract owner can scale the rewardRatePerSecond dynamically to match updated tokenomics.
3. Fail-Safe Mechanism: Inherits OpenZeppelin's custom Pausable state matrix. In case of external market anomalies, staking and reward distributions can be safely frozen.
4. Gas Optimization: Implements customized Solidity compilation architectures using explicit Custom Errors over heavy string reverts, reducing memory allocation runtime overhead.

---

## 🛠️ Tech Stack & Environment

- Language: Solidity ^0.8.24
- Framework: Foundry (Forge)
- Security Extensions: OpenZeppelin Contracts v5 (ReentrancyGuard, Pausable)

---

## 💻 Installation & Testing

### Prerequisites
Ensure you have Foundry installed on your machine.

### Compile Contracts
`bash
forge build