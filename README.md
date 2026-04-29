# Decentralized Verified Resume & Hiring Prototype

CS 595 project — a trustless, blockchain-anchored credential issuance and verification system with a zero-knowledge proof for privacy-preserving GPA screening.

> **Status:** Phase 0 — repo bootstrap. See [`CLAUDE.md`](./CLAUDE.md) for the full implementation plan.

## Architecture (target end-state)

```
┌──────────┐    ┌──────────┐    ┌──────────┐
│  Issuer  │ →  │  Holder  │ →  │ Verifier │
│  (BU)    │    │ (wallet) │    │(employer)│
└──────────┘    └──────────┘    └──────────┘
     │               │                │
     │ signs VC      │ generates ZK   │ checks
     │ uploads to    │ proof          │ on-chain
     │ IPFS, hashes  │                │ + verifies proof
     │ on-chain      │                │
     ▼               ▼                ▼
   ┌──────────────────────────────────────┐
   │  Ethereum Sepolia: CredentialRegistry │
   │  + GpaVerifier (Noir-generated)       │
   └──────────────────────────────────────┘
                    ▲
                    │ stores ciphertext
                    │
                ┌───┴────┐
                │  IPFS  │  (pinned via Pinata)
                └────────┘
```

## Repo layout

```
contracts/   # Hardhat + Solidity (CredentialRegistry, GpaVerifier)
circuits/    # Noir circuits (gpa_threshold)
frontend/    # React + Vite (candidate wallet + employer portal)
scripts/     # cross-cutting helpers (issue, verify, deploy)
docs/        # ADRs, gas reports, schemas, demo script
```

## Prerequisites

Install once on your dev machine:

- Node.js ≥ 20 (`node --version`)
- npm ≥ 10 (`npm --version`)
- Git
- MetaMask browser extension
- Noir + Barretenberg — see [`circuits/README.md`](./circuits/README.md)

External accounts (free tier):

- Sepolia RPC endpoint (Alchemy, Infura, or Ankr)
- Etherscan API key
- Pinata account + JWT
- Sepolia faucet ETH for the deployer wallet

## First-time setup

```bash
# 1. Clone + install per-package deps
cd contracts && npm install && cd ..
cd frontend  && npm install && cd ..

# 2. Configure secrets
cp .env.example .env
# fill in SEPOLIA_RPC_URL, DEPLOYER_PRIVATE_KEY, ETHERSCAN_API_KEY, PINATA_JWT

# 3. Smoke tests
cd contracts && npx hardhat compile && cd ..
cd frontend  && npm run build && cd ..
cd circuits/gpa_threshold && nargo check && cd ../..
```

## Workflow per package

| Package      | Dev                       | Test                  | Build                |
| ------------ | ------------------------- | --------------------- | -------------------- |
| `contracts/` | `npx hardhat node`        | `npx hardhat test`    | `npx hardhat compile`|
| `frontend/`  | `npm run dev`             | (Phase 5+)            | `npm run build`      |
| `circuits/`  | `nargo check`             | `nargo test`          | `nargo compile`      |

## Phase status

See [`CLAUDE.md`](./CLAUDE.md) for the live phase tracker.

| Phase | Description                          | Status      |
| ----- | ------------------------------------ | ----------- |
| 0     | Environment & repo bootstrap         | in progress |
| 1     | CredentialRegistry smart contract    | pending     |
| 2     | Off-chain storage (IPFS + Pinata)    | pending     |
| 3     | ZK circuit (Noir)                    | pending     |
| 4     | Employer verification hook           | pending     |
| 5     | Candidate wallet dashboard (React)   | pending     |
| 6     | Employer verification portal (React) | pending     |
| 7     | End-to-end integration & polish      | pending     |
| 8     | Evaluation & writeup                 | pending     |
