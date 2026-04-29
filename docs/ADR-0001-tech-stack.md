# ADR-0001: Technology stack

- **Status:** Accepted
- **Date:** 2026-04-23
- **Decider:** Jaiveer Raikhy

## Context

CS 595 project: build a decentralized verified resume / hiring prototype with on-chain credential anchoring, off-chain encrypted payloads, and a single ZK proof for privacy-preserving GPA screening. Solo implementation, ~weeks of development time, must produce a live demo on a public testnet.

## Decision

| Layer              | Choice                                              | Why                                                                                         |
| ------------------ | --------------------------------------------------- | ------------------------------------------------------------------------------------------- |
| Smart contracts    | Solidity + Hardhat, Ethereum Sepolia testnet        | Industry standard; great tooling; Sepolia is the most stable public testnet today.          |
| Contract libraries | OpenZeppelin (`AccessControl`, utils)               | Audited, idiomatic, saves us from rolling our own role logic.                               |
| Credential schema  | W3C Verifiable Credentials + DID v1.0               | Required by the proposal; well-defined JSON-LD shape with a known proof field.              |
| Wallet             | MetaMask (browser extension only)                   | Most-used wallet; easy MetaMask + ethers integration; mobile is explicitly out of scope.    |
| Off-chain storage  | IPFS via Pinata pinning service                     | Pinata's free tier guarantees data persistence through the demo period without running a node. |
| ZK tooling         | Noir + Barretenberg (`bb`)                          | Switched from Circom/snarkjs for better DX; auto-exports a Solidity verifier contract.      |
| ZK circuit         | Single circuit: `gpa >= 3.0`, bound to verifier     | Scope-locked per proposal; verifier binding prevents cross-employer threshold inference.    |
| Front-end          | React + Vite + ethers.js                            | Vite is fast, ethers v6 is the current generation, no SSR needed for a wallet UI.           |
| Testing            | Hardhat + Mocha/Chai for contracts                  | Bundled in `@nomicfoundation/hardhat-toolbox`; familiar assertion syntax.                   |
| Package manager    | plain `npm` (no workspaces)                         | Solo dev; each subproject owns its own `node_modules` for clarity.                          |
| Language           | TypeScript everywhere it's supported                | Catch errors at compile time; ethers v6 + React both have first-class TS types.             |
| Team model         | Solo (Jaiveer)                                      | One owner end-to-end; no multi-dev coordination overhead.                                   |
| Deploy target      | Sepolia testnet, live                               | Real testnet demo per evaluation criteria; Hardhat local network kept for iteration only.   |

## Considered alternatives

- **Circom + snarkjs** for ZK — rejected. Steeper learning curve, more boilerplate, no first-class Solidity verifier exporter. Noir's `bb write_solidity_verifier` is a meaningful time saver.
- **Polygon / Arbitrum testnet** instead of Sepolia — rejected for now. Ethereum Sepolia is the canonical educational testnet and the proposal specifies Ethereum. We'll keep gas data comparable to baseline mainnet figures.
- **Truffle / Foundry** instead of Hardhat — rejected. Hardhat has the most mature TypeScript story and ships with the gas reporter, Etherscan verifier, and ethers integration in one toolbox.
- **Next.js** instead of React + Vite — rejected. No SSR needed; we're shipping a SPA wallet/portal, not a content site. Vite is faster to iterate.
- **npm workspaces / pnpm / yarn** — rejected. Solo dev with three independent subprojects (contracts, circuits, frontend); workspaces would add resolution complexity for no payoff.

## Consequences

- Sepolia outages would block the live demo. Mitigation: keep the Hardhat local network functional as a fallback recording target.
- Pinata free-tier rate limits and pin retention are real but acceptable for the demo. Document as a known limitation.
- Solidity ABI / TypeChain types must regenerate after every contract change. We'll script this as part of the test command.
- Noir's compiler version moves quickly; pin a specific `nargo` version once the Phase 3 circuit compiles cleanly.
- All secrets live in a single root `.env` consumed by both contracts (via `dotenv` in `hardhat.config.ts`) and frontend (via Vite's `VITE_` prefix). A leak of `.env` exposes the deployer key — keep it out of git.

## Revisit triggers

- Sepolia is deprecated or replaced.
- The ZK circuit grows past one constraint (e.g., we add a second public claim) — re-evaluate whether Noir is still the right choice.
- The frontend needs server-side data (it shouldn't, but if it did, revisit Next.js).
