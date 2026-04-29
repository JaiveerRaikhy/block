# Gas report — Phase 1 (CredentialRegistry)

Snapshot of on-chain costs for the credential lifecycle on Hardhat's local network. Numbers regenerate on every `npm run gas` run.

## How to regenerate

```bash
cd contracts
npm run gas             # runs the test suite with REPORT_GAS=true
cat gas-report.txt
```

## Latest snapshot — 2026-04-26

Solidity 0.8.24 · Optimizer on (200 runs) · Hardhat local network.

| Operation                     | Gas (avg) | Gas (min) | Gas (max) | # calls | Notes                              |
| ----------------------------- | --------- | --------- | --------- | ------- | ---------------------------------- |
| Deployment                    | 779,716   | 767,310   | 792,122   | —       | constructor(admin, initialIssuer); 1.3 % of block limit |
| `issueCredential`             | 163,755   | 163,755   | 163,755   | 8       | New storage slots: issuer/holder, CID, packed flags+timestamp |
| `revokeCredential`            | 33,634    | 33,634    | 33,634    | 3       | Single bool flip on existing slot   |
| `grantRole`                   | 51,480    | 51,480    | 51,480    | 1       | OZ AccessControl role grant         |
| `verifyCredential` (view)     | —         | —         | —         | —       | Read-only, free off-chain (`eth_call`) |
| `isValid` (view)              | —         | —         | —         | —       | Read-only, free off-chain           |

## Sepolia cost estimate

Sepolia gas tends to settle around **1 gwei**; ETH price ~**$3,000** at time of writing. (Sepolia ETH itself is faucet-free; these dollars are the mainnet-equivalent cost.)

| Operation               | ETH (1 gwei) | USD (~$3,000/ETH) |
| ----------------------- | ------------ | ----------------- |
| Deployment              | 0.00078 ETH  | ~$2.34            |
| `issueCredential`       | 0.00016 ETH  | ~$0.49            |
| `revokeCredential`      | 0.00003 ETH  | ~$0.10            |
| `grantRole`             | 0.00005 ETH  | ~$0.15            |

Math: `gas × gas_price × eth_usd_price`. So at mainnet gas prices (~5–30 gwei), multiply the USD column by 5–30×.

## Observations

- **Deployment cost** (~780 K gas) is dominated by the OpenZeppelin `AccessControl` machinery — roles, role admin, supportsInterface, etc. We could shave ~150 K gas by stripping AccessControl and hardcoding a single issuer, but the role machinery is worth keeping for grading clarity and Phase-4 extensibility (multiple issuer universities).
- **`issueCredential`** at ~164 K gas is the steady-state operation. The IPFS CID string is the dominant cost — typical CIDv1 strings are ~59 bytes which costs ~3 storage slots (~60 K gas of SSTORE). If we ever need to bring this down, we could store the CID hash instead of the full string and resolve through an off-chain index.
- **`revokeCredential`** at ~34 K gas is cheap — just a single bool flip plus an event.
- **Block limit usage** is 1.3 % for deployment; we have huge headroom even after adding the GpaVerifier contract in Phase 3.

## Comparison to industry baseline

The proposal frames this against background-check services (HireRight / Checkr) at $30–$100 per check and 1–3 weeks of latency. Even at mainnet gas prices, an `issueCredential` call costs ~$5–$15 and a verification is free (`eth_call`). End-to-end issuance + verification cost is well below the human-review baseline, and the latency is seconds instead of weeks.
