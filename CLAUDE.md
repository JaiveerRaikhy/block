# CLAUDE.md — Decentralized Verified Resume & Hiring Prototype

This is my (Claude's) internal working plan for guiding Jaiveer through the implementation of the CS 595 project. I will consult this file at the start of every working session, keep it up to date as decisions change, and use it to drive the TodoWrite task list.

---

## 1. Project Snapshot

**Goal:** Build a trustless, blockchain-anchored credential issuance and verification system with a zero-knowledge proof for privacy-preserving GPA screening.

**Actors:**
- **Issuer** — mock university (e.g., "BU") that mints a signed Verifiable Credential.
- **Holder** — candidate with a MetaMask wallet who stores and selectively discloses credentials.
- **Verifier** — mock employer that authenticates credentials on-chain and consumes ZK proofs.

**End-state demo:** Issue → Store (IPFS) → Share → Verify, all through a React UI on Ethereum Sepolia testnet, with a Noir ZK circuit proving GPA ≥ 3.0 bound to the verifier's address.

---

## 2. Locked Technical Decisions (do not re-litigate)

| Layer              | Choice                                             |
| ------------------ | -------------------------------------------------- |
| Smart contracts    | Solidity + Hardhat, Ethereum Sepolia testnet       |
| Contract libraries | OpenZeppelin (access control, utils)               |
| Credential schema  | W3C Verifiable Credentials + DID v1.0              |
| Wallet             | MetaMask (browser extension only — mobile is OoS)  |
| Off-chain storage  | IPFS via Pinata pinning service                    |
| ZK tooling         | Noir + Barretenberg (NOT Circom/snarkjs)           |
| ZK circuit         | Single circuit: `gpa >= 3.0`, bound to verifier addr |
| Front-end          | React + Vite + ethers.js                           |
| Testing            | Hardhat + Mocha/Chai for contracts                 |
| Package manager    | npm (plain, no workspaces)                         |
| Language           | TypeScript everywhere (contracts scripts + frontend) |
| Team model         | Solo implementation (Jaiveer); one owner end-to-end |
| Deploy target      | Ethereum Sepolia testnet (no local-only fallback needed) |

Out of scope (explicitly): real university integrations, mobile wallets, production security audit, key-recovery UX, multi-circuit ZK, jurisdictional compliance.

---

## 3. Working Principles

1. **Iterative vertical slices.** Get a dumb end-to-end path working first (hardcoded credential, no encryption, no ZK), then harden each layer.
2. **Contracts-first on the critical path.** Per the proposal: smart contracts → off-chain storage → ZK layer → React UI. ZK work runs in parallel from day one because of its learning curve.
3. **Mock everything institutional.** No real issuer/verifier onboarding; use local Hardhat keys to simulate BU and an employer.
4. **Keep PII off-chain.** Only hashes and minimal metadata go on-chain. This is both a design and an ethics requirement from the proposal.
5. **Document gas costs as we go** — this is an evaluation criterion, not an afterthought.
6. **Verify at each phase boundary.** Never move on from a phase without running its tests / smoke check.

---

## 4. Phased Implementation Plan

### Phase 0 — Environment & Repo Bootstrap
**Goal:** A reproducible dev environment and clean repo layout.

- [x] Create monorepo skeleton:
  ```
  /contracts      # Hardhat project (Solidity)
  /circuits       # Noir project (nargo)
  /frontend       # React app (wallet + employer portal)
  /scripts        # deploy / issue / verify helpers
  /docs           # ADRs, gas reports, demo script
  ```
- [x] Node ≥ 20, pnpm or npm, git initialized. *(Node 22.22, npm 10.9 verified; `git init` ran in mount but Jaiveer should re-init locally — see notes.)*
- [x] Install Hardhat + OpenZeppelin + ethers + TypeScript. *(`npm install` succeeded in `/contracts`; 595 packages.)*
- [ ] Install Noir (`noirup`) and `bb` (Barretenberg CLI). *(Jaiveer-side; instructions in `circuits/README.md`.)*
- [x] Create `.env.example` with: `SEPOLIA_RPC_URL`, `DEPLOYER_PRIVATE_KEY`, `PINATA_JWT`, `ETHERSCAN_API_KEY`.
- [ ] MetaMask installed; import a dev account funded via Sepolia faucet. *(Jaiveer-side.)*
- [ ] Pinata free-tier account + JWT token. *(Jaiveer-side.)*
- [x] `README.md` stub; `docs/ADR-0001-tech-stack.md` capturing the locked choices above.

**Exit criteria:** `cd contracts && npx hardhat compile` succeeds on an empty project; `nargo --version` works; a React dev server boots.

**Verification status (sandbox):**
- ✅ Frontend: `npm install` + `npx tsc --noEmit` + `npx vite build` all pass (143 KB bundle).
- ⚠️ Hardhat compile: blocked by sandbox proxy on `binaries.soliditylang.org`. Will succeed on Jaiveer's machine; the toolchain itself is wired correctly.
- ⏳ Noir: install + `nargo check` to be done by Jaiveer locally.

**Jaiveer's side to finish Phase 0 on his machine:**
1. `cp .env.example .env` and fill in real secrets.
2. Install Noir + Barretenberg per `circuits/README.md`.
3. `cd contracts && npx hardhat compile` — confirms Solidity compiler downloads and Placeholder builds.
4. `cd circuits/gpa_threshold && nargo check && nargo test` — confirms ZK toolchain.
5. Optional: `git init`, `git add -A`, `git commit -m "Phase 0"` — sandbox can't manage `.git` properly, so re-initialize on the host.

---

### Phase 1 — Credential Registry Smart Contract
**Goal:** An on-chain source of truth for credential hashes.

- [x] `contracts/CredentialRegistry.sol`:
  - `issueCredential(address holder, bytes32 credentialHash, string ipfsCID)` — onlyIssuer.
  - `revokeCredential(bytes32 credentialHash)` — onlyIssuer that issued it.
  - `verifyCredential(bytes32 credentialHash) view returns (issuer, holder, ipfsCID, revoked, issuedAt, exists)`.
  - `isValid(bytes32)` convenience helper.
  - Events: `CredentialIssued`, `CredentialRevoked`.
  - Custom errors: `InvalidHolder`, `InvalidHash`, `EmptyCID`, `AlreadyIssued`, `NotIssued`, `AlreadyRevoked`, `NotOriginalIssuer`.
  - Uses OpenZeppelin `AccessControl` for `ISSUER_ROLE`. Constructor takes `(admin, initialIssuer)`.
- [x] Hardhat tests in `/contracts/test/CredentialRegistry.t.ts` — 14 cases covering: deployment role grants, issue happy path + 5 reject paths, revoke happy path + 4 reject paths, verifyCredential/isValid for unknown.
- [x] Deploy script `/contracts/scripts/deploy.ts` — writes `deployments/<network>.json`, auto-verifies on Etherscan if key present.
- [x] Issuer-grant helper `/contracts/scripts/grant-issuer.ts`.
- [x] `hardhat-gas-reporter` wired in `hardhat.config.ts` (gated on `REPORT_GAS=true`); `npm run gas` shortcut.
- [x] Gas report template `docs/gas-report-phase1.md` (numbers to be filled after first local run).
- [x] Run `npm test` on Jaiveer's machine — 16/16 tests green (added 2 cases during fix-up).
- [x] Run `npm run gas`; numbers captured in `docs/gas-report-phase1.md` (deploy ~780 K, issue ~164 K, revoke ~34 K).
- [x] Deploy to Sepolia: **`0xB2FEcC4cB53001E28d4bFE9056827D5CB4c2fBFF`** (tx `0x57ce846b…f91d31e`).
- [x] Etherscan verification confirmed: https://sepolia.etherscan.io/address/0xB2FEcC4cB53001E28d4bFE9056827D5CB4c2fBFF#code
- [x] Switched `etherscan.apiKey` to v2 single-string form in `hardhat.config.ts`.

**Exit criteria:** All contract tests green; deployed + verified contract address shared; gas numbers captured.

**Sandbox verification:**
- ✅ `CredentialRegistry.sol` compiles cleanly via solc 0.8.24 (3491 bytes of bytecode, well under 24 KB limit).
- ⚠️ `npx tsc --noEmit` errors on test/script files because typechain types aren't generated yet — they appear after `hardhat compile` runs on host. Expected; not a code issue.

**Jaiveer's runbook for Phase 1 on host:**
```bash
cd contracts
rm contracts/Placeholder.sol.bak  # leftover from sandbox rename
rm _check_sol.js                  # leftover sandbox helper
npx hardhat compile               # generates artifacts + typechain types
npm test                          # all 14 tests should pass
npm run gas                       # writes gas-report.txt; paste into docs/
# fill in .env, then:
npm run deploy:sepolia            # deploys + auto-verifies on Etherscan
```

---

### Phase 2 — Off-Chain Storage (IPFS + Pinata)
**Goal:** Encrypted VC payload lives on IPFS, hash matches on-chain record.

- [x] Define VC JSON schema in `/docs/vc-schema.md` — W3C VC + envelope spec + verifier checklist.
- [x] Shared TS libs (`contracts/scripts/lib/`, mirrored into `frontend/src/lib/`):
  - `canonicalize.ts` — RFC 8785-style canonical JSON (deterministic byte output).
  - `crypto.ts` — X25519 + HKDF-SHA256 + AES-256-GCM envelope; `@noble/*` for browser parity.
  - `vc.ts` — `buildSignedVc` / `verifyVcSignature` using `personal_sign` over canonical VC.
  - `pinata.ts` — `pinJSON` (Bearer JWT) + `fetchJSON` (gateway).
- [x] Issuer script `/contracts/scripts/issue.ts`:
  1. Build VC JSON. 2. Sign with issuer's Sepolia key. 3. Encrypt to holder X25519.
  4. Pin envelope to IPFS via Pinata. 5. `credentialHash = keccak256(canonical(envelope))`.
  6. Call `issueCredential(holder, credentialHash, cid)`. Persists `issuances/<network>/<hash>.json`.
- [x] Holder-side script `/contracts/scripts/fetch-credential.ts` — full round-trip (read on-chain → fetch IPFS → re-hash → decrypt → verify signature).
- [x] Holder X25519 keypair generator `/contracts/scripts/gen-holder-key.ts`.
- [x] Frontend helper `/frontend/src/lib/credentials.ts` — `listCredentialsForHolder`, `fetchAndDecrypt`, `loadHolderKey`/`saveHolderKey`/`ensureHolderKey`.
- [x] Hardhat integration test `/contracts/test/IssueFlow.t.ts` — happy path + 3 negative cases (tampered envelope, wrong key, tampered VC body), stubbing IPFS in-memory so they run offline.
- [x] Sandbox smoke test: pure-TS round-trip (no Hardhat, no Pinata) passes — encrypt → decrypt is byte-perfect; tampering detected; wrong key rejected; tampered VC signature rejected.

**Exit criteria:** A script can mint a real credential to a test holder and a helper can pull + decrypt it using only the holder's private key + on-chain CID.

**Sandbox verification:**
- ✅ TS lib type-checks clean in both `contracts/` and `frontend/`.
- ✅ `_smoke.ts` round-trip: ciphertext = 1014 bytes; all 6 assertions pass.
- ⚠️ Hardhat-mocha tests not executed (sandbox can't fetch solc); Jaiveer runs `npm test` on host.

**Jaiveer's runbook for Phase 2 on host:**
```bash
# 1. Replace the placeholder PINATA_JWT in .env with a real one from
#    https://app.pinata.cloud/ → API Keys → New Key → Admin → Generate JWT.
#    (Current value is only 20 chars — that's a placeholder.)

# 2. Install the new deps in both packages.
cd contracts && npm install
cd ../frontend && npm install

# 3. Generate a holder X25519 keypair (saved to contracts/keys/holder-default.json).
cd ../contracts
npx hardhat run scripts/gen-holder-key.ts
# Copy the printed HOLDER_ENC_PUBKEY=… line for the next step.

# 4. Run the offline integration test (no IPFS needed).
npm test
# Should be 16 (Phase 1) + 4 (Phase 2) = 20 tests passing.

# 5. End-to-end on Sepolia: issue a real VC and pin it to IPFS.
HOLDER_ADDRESS=0xYourSecondMetaMaskAddress \
HOLDER_ENC_PUBKEY=0x<paste from step 3> \
  npm run issue:sepolia
# Note the printed credHash and IPFS CID.

# 6. Round-trip fetch + decrypt + verify.
CREDENTIAL_HASH=0x<from step 5> \
HOLDER_KEY_FILE=keys/holder-default.json \
  npm run fetch:sepolia
# Should print "✓ envelope hash matches", "✓ decrypted VC", "✓ VC signature valid".
```

---

### Phase 3 — ZK Circuit (Noir) — runs in parallel starting Phase 0
**Goal:** Candidate can prove GPA ≥ 3.0 without revealing the value, bound to one verifier.

- [x] `/circuits/gpa_threshold/src/main.nr` — real circuit:
  - Private witness: `gpa_scaled: u32`, `salt: Field`, `holder_address: Field`.
  - Public inputs: `threshold: u32`, `attrs_hash: Field`, `verifier_address: Field`, `credential_hash: Field`.
  - Constraints: `gpa_scaled <= 400`; `gpa_scaled >= threshold`;
    `poseidon::bn254::hash_3([gpa_scaled, salt, holder_address]) == attrs_hash`;
    verifier + credential binding via the public-input vector.
- [x] In-circuit Nargo tests (5): pass-above-threshold, pass-at-threshold, fail-below-threshold, fail-on-attrs-mismatch, fail-on-out-of-range-GPA.
- [x] `Prover.toml` updated to match the new signature (placeholder `attrs_hash`; the proper flow uses the JS wrapper to compute it).
- [x] Shared `attrs_hash` helper (`contracts/scripts/lib/attrs.ts`, mirrored in `frontend/src/lib/attrs.ts`) — wraps Aztec poseidon via `@aztec/bb.js` so issuer (Node) and holder (browser) compute identical values.
- [x] JS proof-gen wrapper `/frontend/src/lib/zk.ts` — `proveGpaThreshold` + `verifyGpaThreshold` skeleton using `@noir-lang/noir_js` + `@aztec/bb.js`; lazy-imports both libs.
- [ ] Compile with `nargo compile` and run `nargo test` on host (sandbox can't run nargo).
- [ ] Export Solidity verifier contract via `bb write_solidity_verifier`; commit to `/contracts/contracts/GpaVerifier.sol`.
- [ ] Copy `circuits/gpa_threshold/target/gpa_threshold.json` into `frontend/src/zk-artifacts/`.
- [ ] First end-to-end browser proof: `proveGpaThreshold` followed by `verifyGpaThreshold` returns `true` for valid input, throws for bad witness.

**Exit criteria:** `GpaVerifier.verify(proof, publicInputs)` returns true on-chain for a legit proof; cross-verifier replay fails (Phase 4 wires the on-chain side).

**Sandbox verification:**
- ✅ Circuit + tests written.
- ✅ TS helpers (`attrs.ts`, `zk.ts`) type-check clean in both packages.
- ⚠️ `nargo compile` / `nargo test` / `bb write_solidity_verifier` only runnable on host (toolchain isn't in sandbox).

**Jaiveer's runbook for Phase 3 on host:**
```bash
cd circuits/gpa_threshold
nargo check                   # syntax + type check
nargo test                    # all 5 in-circuit tests should pass
nargo compile                 # produces target/gpa_threshold.json

# Generate proving + verification keys, then export the on-chain verifier.
bb write_vk -b ./target/gpa_threshold.json -o ./target/vk
bb write_solidity_verifier -k ./target/vk -o ../../contracts/contracts/GpaVerifier.sol

# Make the artifact available to the frontend.
mkdir -p ../../frontend/src/zk-artifacts
cp ./target/gpa_threshold.json ../../frontend/src/zk-artifacts/

# (Phase 4) recompile the registry against the new GpaVerifier.sol.
cd ../../contracts
npm install @aztec/bb.js          # for attrs.ts on the issuer side
npx hardhat compile               # picks up GpaVerifier.sol
```

> The Aztec stack churns — if `bb write_solidity_verifier` flag names differ
> on your installed `bb` version, run `bb --help` and adjust. Same goes for
> the `Barretenberg.poseidon2Hash` vs `BarretenbergSync.poseidonHash` API in
> `attrs.ts` (the helper sniffs both).

---

### Phase 4 — Employer Verification Hook
**Goal:** Employer portal can authenticate credential + ZK proof in under 10s.

- [x] Extended `CredentialRegistry` with:
  - `attrsHash` field on every credential (commitment to gpa+salt+holder).
  - `gpaVerifier` slot + `setGpaVerifier(addr)` admin hook so the verifier can be swapped without redeploying the registry.
  - `verifyWithProof(bytes32 credentialHash, bytes proof, bytes32[] publicInputs) returns (bool)` performs five binding checks:
    1. credential exists and is not revoked
    2. `publicInputs.length == 12` (4 user publics + 8 Honk pairing-point fields)
    3. `publicInputs[1] == storedAttrsHash`
    4. `address(uint160(publicInputs[2])) == msg.sender` (verifier binding)
    5. `publicInputs[3] == credentialHash` (credential binding)
    Then `gpaVerifier.verify(proof, publicInputs)` and emits `VerificationPerformed(verifier, credentialHash, threshold, true)`.
- [x] `MockGpaVerifier.sol` (test-only) returns a constructor-controlled bool, so registry tests cover every branch without shipping a real proof.
- [x] Tests rewritten + extended: 16 legacy + 11 Phase 4 = 27 contract tests.
- [x] `IssueFlow.t.ts` updated to the new 4-arg `issueCredential` + 7-field `verifyCredential` shape.
- [x] `deploy.ts` deploys `HonkVerifier` (or reuses one via `REUSE_VERIFIER`) and wires it into the registry constructor.
- [x] `issue.ts` computes `attrsHash = pedersen_hash([gpaScaled, salt, holder])` via `lib/attrs.ts` and passes it into `issueCredential`. The VC's `credentialSubject` now carries `gpaScaled` + `salt` (issuer-signed, holder-readable) so the holder can later build a witness.
- [x] `fetch-credential.ts` recomputes `attrsHash` from the decrypted VC and asserts it matches the on-chain commitment.
- [x] Frontend `credentials.ts` ABI updated to the new event + view shape; `verifyWithProof` exposed for Phase 6.
- [x] Frontend `zk.ts` switched to the keccak Fiat-Shamir transcript (matches `bb write_vk --oracle_hash keccak`) so on-chain `verifyWithProof` will accept proofs generated in the browser.
- [x] Compile-clean on host after switching `GpaVerifier.sol` override to `viaIR: false` (legacy codegen sidesteps the Yul "no memoryguard" stack-too-deep against Aztec's auto-generated assembly).
- [x] **Full test suite green on host: 33/33 passing** (4 deployment + 7 issue + 5 revoke + 2 verify/isValid + 11 verifyWithProof + 4 IssueFlow round-trip). Every Phase 4 binding check covered: verifier-not-set, revoked, wrong publicInputs count, attrsHash mismatch, verifier-addr mismatch, credential-hash mismatch, ProofRejected, admin swap, non-admin swap denied.
- [x] **Sepolia deployments (2026-04-29 redeploy).** All Etherscan-verified:
  - ZKTranscriptLib (linked, unchanged): `0x7Cc2F153003C446fD690FAf37a8f095fC49305dc`
  - HonkVerifier (GpaVerifier, unchanged): `0x7e9a4F847B7411673d67e65B1ED41B3B538ebDB4`
  - **CredentialRegistry (publicInputs=4 layout — CURRENT):** `0xfE21B26a7b74eC2f597482Ba9639362AD4c664d3` (deploy tx `0xa5ed026c…b6e3b`).
  - Old registry `0x58CaCedF…29E34` (publicInputs=12 — INCORRECT) is dead. Re-deployed via `REUSE_VERIFIER + REUSE_TRANSCRIPT_LIB` so only the registry bytecode changed.
  - Linked HonkVerifier → ZKTranscriptLib via `libraries:` in `deploy.ts`.
  - Compiler chain to fit EIP-170: legacy codegen (`viaIR: false`), `runs: 1`, `metadata.bytecodeHash: "none"`, `evmVersion: "cancun"` (PUSH0). Final deployed size cleared 24,576 bytes.
- [ ] **Jaiveer (host):** re-issue a test credential using the updated `issue.ts` so we have an `attrsHash`-bearing record on the new registry.
- [ ] **Jaiveer (host):** smoke-run `verifyWithProof` from a Hardhat task once a real proof is generated.

**Exit criteria:** Single contract call delivers the "is this candidate above the bar?" answer in < 10s, with verifier-binding so the proof can't be replayed.

**Sandbox verification:**
- ✅ Frontend `tsc --noEmit` passes after the ABI + zk.ts changes.
- ⚠️ `cd contracts && npm test` not executed in sandbox (needs solc download). Jaiveer runs on host.

**Jaiveer's runbook for Phase 4 on host:**
```bash
cd contracts

# 1. Compile + run the full test suite (now ~27 tests).
npx hardhat compile
npm test

# 2. (Optional) re-capture gas numbers for the writeup.
REPORT_GAS=true npm test

# 3. Redeploy registry + GpaVerifier to Sepolia (links them automatically).
npm run deploy:sepolia
# Note the new GpaVerifier address + new CredentialRegistry address.

# 4. Re-issue a test credential against the new registry.
HOLDER_ADDRESS=0xa5D424946F93860c257eD646218259D8BCEC04E8 \
HOLDER_ENC_PUBKEY=0x<paste from gen-holder-key> \
  npm run issue:sepolia
# Should print credHash, attrsHash, IPFS CID.

# 5. Round-trip test (now also asserts attrsHash matches).
CREDENTIAL_HASH=0x<from step 4> \
HOLDER_KEY_FILE=keys/holder-default.json \
  npm run fetch:sepolia
# Should print all 4 ✓ checks (envelope, decrypt, signature, attrsHash).
```

---

### Phase 5 — Candidate Wallet Dashboard (React)
**Goal:** Holder UX for receiving, inspecting, and selectively disclosing credentials.

- [ ] React + Vite + TypeScript app.
- [ ] MetaMask connect via `wagmi` or raw `ethers.BrowserProvider`.
- [ ] Screens:
  - **My Credentials** — list of credentials held (read registry events filtered by holder).
  - **Credential Detail** — decrypt + render VC fields; show issuer address + signature status.
  - **Share with Employer** — input for verifier address + threshold; generate ZK proof; produce a shareable payload (proof + publicInputs + credentialHash).
- [ ] Persist only in-memory + localStorage for UX (no remote backend).

**Exit criteria:** A fresh browser with MetaMask connected can display credentials and produce a valid proof bundle.

---

### Phase 6 — Employer Verification Portal (React)
**Goal:** Employer UX for pasting a proof bundle and getting a ✅/❌ in seconds.

- [ ] Separate route/app in the same frontend project (`/employer`).
- [ ] Connect with MetaMask (employer's address is the verifier binding).
- [ ] Paste proof bundle → call `verifyWithProof` → display result + gas cost + timing.

**Exit criteria:** End-to-end demo: issue → store → share → verify runs under 10 seconds for the verify step.

---

### Phase 7 — End-to-End Integration & Polish
- [ ] Full scripted demo run: simulated BU issues a VC to a candidate; candidate generates a proof for a mock employer; employer verifies and logs the event.
- [ ] Record a screen capture for the final presentation.
- [ ] Finalize gas cost report (`docs/gas-report-final.md`).
- [ ] Document known limitations (key recovery, IPFS pinning churn, threshold proof inference).
- [ ] Write `README.md` with setup instructions, architecture diagram, and demo steps.

**Exit criteria:** A reviewer following `README.md` can reproduce the demo in under 30 minutes.

---

### Phase 8 — Evaluation & Writeup
Map each proposal evaluation criterion to evidence:

| Criterion               | Evidence artifact                                  |
| ----------------------- | -------------------------------------------------- |
| Credential Issuance     | Etherscan tx + test in Phase 1/2                   |
| Instant Verification    | Timed verification in Phase 6 (< 10s)              |
| ZK Proof Functionality  | Phase 3 test suite + live Phase 6 verification     |
| Privacy Preservation    | Schema review + IPFS-only PII audit note           |
| Gas Cost Benchmarking   | `docs/gas-report-final.md`                         |
| End-to-End Demo         | Recorded video + README reproduction steps        |

---

## 5. Risk Register (mirrors proposal Challenges slide)

| Risk                         | Mitigation                                              |
| ---------------------------- | ------------------------------------------------------- |
| Noir learning curve          | Start Phase 3 on day one; timebox circuit to GPA only.  |
| Cross-verifier ZK inference  | Verifier-address binding is a hard public input.        |
| Key loss                     | Out of scope — document as limitation.                  |
| IPFS unpinning               | Pinata pinning + local IPFS node backup during demo.    |
| Smart contract bugs          | OZ libs, peer review, Hardhat coverage > 90%.           |
| Sepolia flakiness            | Have a Hardhat-local fallback demo recording.           |

---

## 6. Session Startup Ritual (what I do each time we work)

1. Re-read this CLAUDE.md.
2. Check which phase we're in; confirm with Jaiveer.
3. Pull a TodoWrite list scoped to the current phase's unchecked items.
4. Run any verification commands for the previous phase to confirm nothing regressed.
5. Before ending a session, update the phase checklists in this file and summarize state.

---

## 7. Setup Decisions (resolved 2026-04-23)

1. **Package manager:** plain `npm`. No workspaces — each of `/contracts`, `/circuits`, `/frontend` has its own `package.json`.
2. **Language:** TypeScript everywhere it's supported (Hardhat scripts, tests, frontend, ZK JS wrappers). Solidity and Noir obviously stay as-is.
3. **Team model:** Jaiveer implements solo. No need for multi-dev lint hooks, but Claude will still enforce formatting (Prettier + ESLint) for cleanliness and grading.
4. **ZK ownership:** Jaiveer owns the ZK workstream in parallel with contracts from Phase 0.
5. **Demo target:** Ethereum Sepolia testnet, live. No local-only fallback plan needed, but we'll keep the Hardhat network functional for fast iteration during development.

---

_Last updated: 2026-04-29 (Phase 4 end-to-end debug. Three drift bugs fixed across the layer cake:_
_(1) `randomSaltHex` now reduces mod BN254 p so Noir's ABI encoder accepts every salt;_
_(2) `prove-and-verify.ts` ported to bb.js v4 API: `Barretenberg.new()` + `UltraHonkBackend(bytecode, api)` + `{ verifierTarget: "evm" }` (ZK keccak-transcript variant matching the deployed verifier);_
_(3) **`CredentialRegistry.EXPECTED_PUBLIC_INPUTS` 12 → 4.** The auto-generated `HonkVerifier.verify` asserts `publicInputs.length == vk.publicInputsSize - PAIRING_POINTS_SIZE = 4`, and `loadProof` reads the 8 pairing-point fields from the proof bytes' prefix. The registry was checking against the wrong layout; tests passed only because `MockGpaVerifier` ignores the array. Tests + prove script now build 4-entry arrays. **Action: redeploy ONLY the registry (HonkVerifier `0x7e9a…bDB4` and ZKTranscriptLib `0x7Cc2…05dc` stay), then re-issue a test credential and re-run `prove:sepolia`.**)._
