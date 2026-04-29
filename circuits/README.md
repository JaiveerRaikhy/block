# Circuits — Noir + Barretenberg

Zero-knowledge circuits for the Decentralized Verified Resume project.

## Layout

```
circuits/
└── gpa_threshold/        # proves gpa >= threshold, bound to a verifier address
    ├── Nargo.toml
    └── src/
        └── main.nr
```

## Toolchain install (one-time, on your dev machine)

Noir and Barretenberg do not install via npm — they have their own version managers.

### Install `noirup` and `nargo`

```bash
curl -L https://raw.githubusercontent.com/noir-lang/noirup/main/install | bash
# restart shell, then:
noirup
```

This installs the latest stable `nargo`. Pin a version with `noirup -v 0.34.0` if needed.

### Install `bbup` and `bb` (Barretenberg CLI)

```bash
curl -L https://raw.githubusercontent.com/AztecProtocol/aztec-packages/master/barretenberg/bbup/install | bash
# restart shell, then:
bbup
```

Verify:

```bash
nargo --version
bb --version
```

## Smoke test (Phase 0)

```bash
cd circuits/gpa_threshold
nargo check       # validates Noir source
nargo compile     # produces target/gpa_threshold.json
nargo test        # runs the in-circuit unit test
```

## Phase 3 work (real circuit) lives here

When we get to Phase 3, `main.nr` will be rewritten with:
- private inputs: `gpa` (scaled u32), `credential_hash`, holder commitment
- public inputs: `threshold`, `verifier_address`, `credential_hash_pub`
- Poseidon-based binding to the verifier address

The Solidity verifier will be exported with:

```bash
bb write_solidity_verifier -k ./target/vk -o ../../contracts/contracts/GpaVerifier.sol
```
