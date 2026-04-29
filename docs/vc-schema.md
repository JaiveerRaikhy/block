# Verifiable Credential Schema

The off-chain credential payload is a [W3C Verifiable Credential v1.1](https://www.w3.org/TR/vc-data-model/) JSON document, signed by the issuer's Ethereum key and encrypted to the holder before being pinned to IPFS.

Only the **encrypted blob** ever leaves the issuer's machine. On-chain we store only:

- `credentialHash` — `keccak256(canonical(envelope))`
- `ipfsCID` — pointer to the encrypted envelope on IPFS
- `issuer`, `holder`, `issuedAt`, `revoked`

## 1. Plaintext VC document

```json
{
  "@context": [
    "https://www.w3.org/2018/credentials/v1",
    "https://w3id.org/security/suites/eip191-2021/v1"
  ],
  "type": ["VerifiableCredential", "UniversityDegreeCredential"],
  "id": "urn:uuid:9b8e2c8e-0a8a-4b8e-9d2c-3f4a5b6c7d8e",
  "issuer": {
    "id": "did:ethr:sepolia:0x2B6E16f1E433F048a998c5f68088821242A1B6eC",
    "name": "Boston University (mock)"
  },
  "issuanceDate": "2026-04-26T22:50:36.000Z",
  "credentialSubject": {
    "id": "did:ethr:sepolia:0xHolderAddress...",
    "degree": {
      "type": "BachelorDegree",
      "name": "Bachelor of Science in Computer Science",
      "school": "College of Arts and Sciences"
    },
    "gpa": 3.42,
    "graduationDate": "2026-05-15",
    "major": "Computer Science"
  },
  "proof": {
    "type": "EcdsaSecp256k1RecoverySignature2020",
    "created": "2026-04-26T22:50:36.000Z",
    "proofPurpose": "assertionMethod",
    "verificationMethod": "did:ethr:sepolia:0x2B6E...#controller",
    "jws": "0x<65-byte signature over keccak256 of canonical VC>"
  }
}
```

### Field notes

- **`id`**: a fresh UUID per credential — also salts the `credentialHash` so two students with identical degrees still get distinct hashes.
- **`issuer.id` / `credentialSubject.id`**: DIDs in the `did:ethr` method, scoped to Sepolia. The address inside the DID is the same Ethereum address that holds `ISSUER_ROLE` on the registry. No DID resolver is required; the verifier can match the address directly.
- **`gpa`**: a decimal number, kept in plaintext inside the VC. The ZK circuit (Phase 3) reads a scaled `u32` (e.g. `342` for 3.42) so the integer comparison is constraint-cheap.
- **`proof.jws`**: a 65-byte ECDSA signature (`r ‖ s ‖ v`) produced by the issuer over the keccak256 hash of the canonicalized VC (see §3). The verifier recovers the signing address from the signature and checks it equals `issuer.id`'s address.

## 2. Encrypted envelope (what actually gets pinned)

```json
{
  "version": 1,
  "alg": "ECIES-X25519-AES256GCM",
  "ephemeralPubkey": "<base64url 32 bytes>",
  "iv": "<base64url 12 bytes>",
  "authTag": "<base64url 16 bytes>",
  "ciphertext": "<base64url N bytes>"
}
```

Encryption flow:

1. Issuer obtains the holder's **encryption public key** (X25519, 32 bytes). Out-of-band for the prototype; in a real deployment this would be discovered via the holder's DID document.
2. Issuer generates an ephemeral X25519 keypair `(eph_sk, eph_pk)`.
3. Shared secret: `ss = X25519(eph_sk, holder_pk)`.
4. Symmetric key: `key = HKDF-SHA256(ss, salt = ephemeralPubkey ‖ holder_pk, info = "vc-encrypt-v1", length = 32)`.
5. Encrypt the canonicalized plaintext VC with `AES-256-GCM(key, iv = random(12), aad = credential_uuid)`.
6. Output the envelope above.

Decryption mirrors steps 1–5 with `holder_sk` and the published `ephemeralPubkey`.

This is a stripped-down sealed-box scheme. It gives confidentiality + authenticity (via GCM tag) and binds the ciphertext to the holder's encryption keypair without requiring a long-lived shared secret.

### Why a separate encryption key?

Ethereum addresses are derived from secp256k1 *signing* keys; you cannot derive a Diffie-Hellman secret from someone's address alone. MetaMask exposes a separate X25519 encryption key via `eth_getEncryptionPublicKey` (deprecated in Snaps but still available in extension). In the prototype we generate the holder's encryption key locally and store it in the wallet UI; in production this would round-trip through MetaMask.

## 3. Canonicalization

Both the signature step and the on-chain hash use **JCS (RFC 8785)**-style canonical JSON:

- UTF-8.
- Object keys sorted lexicographically.
- No insignificant whitespace.
- Numbers in the shortest IEEE-754 round-trip form (e.g. `3.42`, not `3.4200`).

For the prototype we approximate JCS with `JSON.stringify(value, sortedKeys)`. A real deployment should use a vetted library (e.g. `canonicalize`).

## 4. Hashing rule

```
credentialHash = keccak256(utf8(canonical(envelope)))
```

The envelope (not the plaintext VC) is hashed because only the envelope ever leaves the issuer — it's what the verifier can re-fetch from IPFS and re-hash to confirm integrity.

## 5. Verification checklist (what the employer portal does)

1. Read `(issuer, holder, ipfsCID, revoked, issuedAt, exists)` via `verifyCredential(credentialHash)`.
2. Reject if `!exists` or `revoked`.
3. Fetch the envelope from IPFS at `ipfsCID`. Re-hash and confirm it matches `credentialHash`.
4. Holder decrypts and shares the plaintext VC (or a ZK proof over it).
5. Recover the signer from `proof.jws`; confirm it matches the on-chain `issuer`.
6. (Phase 3+) Verify the ZK proof bundle against `GpaVerifier`.

Steps 1–2 are on-chain; 3–5 are off-chain `eth_call`-free work; step 6 is one more `eth_call`.
