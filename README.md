# Arventis Staking Protocol ⚡

[![Solidity](https://img.shields.io/badge/Solidity-0.8.24-blue.svg)](https://soliditylang.org/)
[![Framework](https://img.shields.io/badge/Framework-Foundry-red.svg)](https://getfoundry.sh/)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)

A production-grade, time-locked ERC-20 staking protocol engineered by Arventis Labs. Built with an uncompromised focus on smart contract security, strict gas optimization via tight storage packing, and modular emergency controls.

---

## 🏛️ Architecture & Security Highlights

Unlike naive staking implementations, ArventisStaking incorporates senior-level DeFi design patterns to guard against common attack vectors and state vulnerabilities:

* Tightly Packed Storage (Gas Efficiency): Optimized state storage down to a single 32-byte slot (StakeInfo) using tight variable packing (uint128, uint64, uint32, uint16, bool). This drastically reduces SSTORE and SLOAD execution overhead.
* SafeERC20 Integration: Enforces OpenZeppelin's SafeERC20 wrapper for token interactions (safeTransfer / safeTransferFrom), neutralizing non-standard ERC-20 behaviors (e.g., missing boolean return values like USDT).
* Decoupled Reward Accounting: Tracks user yield continuously using lastClaimTimestamp per stake position. Users can harvest active rewards at any time without needing to exit or un-stake their locked principal.
* Non-Reentrant & Pausable Matrix: Integrated with OpenZeppelin's ReentrancyGuard and Pausable modules, providing circuit-breaker capabilities during extreme market anomalies or emergencies.
* Custom Error Architecture: Replaced legacy revert strings with native Custom Errors, lowering contract deployment size and runtime transaction costs.

---

## ⚙️ Time-Lock Incentivization Matrix

| Lock Duration | Multiplier | Boost Ratio |
| :--- | :--- | :--- |
| Flex (0 Days) | 100 | 1.0x Base Rate |
| 30 Days | 120 | 1.2x Boosted Rate |
| 90 Days | 150 | 1.5x Max Boosted Rate |

---

## 🛠️ Tech Stack & Dependencies

* Language: Solidity ^0.8.24
* Development Framework: Foundry (forge / cast)
* Security Standards: OpenZeppelin Contracts v5.x (SafeERC20, ReentrancyGuard, Pausable, Ownable)

---

## 🚀 Getting Started & Testing

### Prerequisites

Ensure you have [Foundry](https://getfoundry.sh/) installed:

`bash
curl -L [https://foundry.paradigm.xyz](https://foundry.paradigm.xyz) | bash
foundryup