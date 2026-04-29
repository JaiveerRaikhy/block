// Phase 3 - GPA threshold circuit.
//
// PROVES (in zero knowledge):
//   "I hold an issuer-attested credential whose `gpa_scaled` value is
//    >= the public `threshold`, and this proof is bound to a specific
//    verifier and a specific on-chain credential."
//
// REVEALS:
//   - threshold        (the bar the verifier set)
//   - attrs_hash       (the commitment that's anchored on chain)
//   - verifier_address (so the proof cannot be replayed elsewhere)
//   - credential_hash  (so the proof cannot be re-targeted to another credential)
//
// HIDES:
//   - gpa_scaled (the candidate's actual GPA)
//   - salt       (random value that prevents brute-forcing attrs_hash)
//   - holder_address (kept private inside the witness)
//
// SCALING:
//   GPA is encoded as a u32 multiplied by 100, so 3.42 -> 342, 3.00 -> 300.
//   Range bound: 0 <= gpa_scaled <= 400.
//
// BINDING:
//   `attrs_hash = pedersen_hash([gpa_scaled, salt, holder_address])` is
//   committed in the encrypted VC payload AND anchored on chain (Phase 4
//   retrofit). Without this, the prover could simply set gpa_scaled = 400
//   and lie. With this, the prover must know the same `(gpa, salt, holder)`
//   triple the issuer attested to.
//
// HASH CHOICE:
//   Modern Noir std lib's `Poseidon2` struct is module-private in some
//   nargo releases (the `hash` method is gated). `std::hash::pedersen_hash`
//   has been a stable, public free function for many releases, and
//   @aztec/bb.js exposes a matching `pedersenHash`, so issuer (Node) and
//   prover (browser) can compute identical attrs_hash values.

fn main(
    // ---- private witness ----
    gpa_scaled: u32,
    salt: Field,
    holder_address: Field,

    // ---- public inputs ----
    threshold: pub u32,
    attrs_hash: pub Field,
    verifier_address: pub Field,
    credential_hash: pub Field,
) {
    // 1. Range + threshold checks.
    //    A 4-year US scale tops out at 4.00, so 400 is the upper sanity bound.
    assert(gpa_scaled <= 400);
    assert(gpa_scaled >= threshold);

    // 2. Issuer-attestation binding.
    //    The verifier provides `attrs_hash` from on-chain. The prover must
    //    know the witness `(gpa_scaled, salt, holder_address)` that hashes
    //    to it. This is what stops a candidate from inflating their GPA.
    let computed = std::hash::pedersen_hash([gpa_scaled as Field, salt, holder_address]);
    assert(computed == attrs_hash);

    // 3. Verifier + credential binding.
    //    Both are `pub`, which means they are committed into the proof's
    //    public-input vector. A proof generated for verifier A cannot be
    //    re-presented to verifier B because the public-input check fails.
    //    Touching them here keeps the Noir compiler from optimising the
    //    parameters out (and makes the binding intent explicit).
    let _proof_binding = verifier_address + credential_hash;
}

// ---------------------------------------------------------------------------
// Tests - run with `nargo test`. These execute the constraint system the same
// way the verifier will, so they catch logic bugs before any proving happens.
// ---------------------------------------------------------------------------

#[test]
fn passes_when_gpa_meets_threshold() {
    // gpa = 3.42, threshold = 3.00.
    let gpa: u32 = 342;
    let salt: Field = 0x1234567890abcdef;
    let holder: Field = 0xa5d424946f93860c257ed646218259d8bcec04e8;
    let attrs = std::hash::pedersen_hash([gpa as Field, salt, holder]);
    main(gpa, salt, holder, 300, attrs, 0xdead, 0xbeef);
}

#[test]
fn passes_when_gpa_equals_threshold() {
    let gpa: u32 = 300;
    let salt: Field = 42;
    let holder: Field = 7;
    let attrs = std::hash::pedersen_hash([gpa as Field, salt, holder]);
    main(gpa, salt, holder, 300, attrs, 1, 2);
}

#[test(should_fail)]
fn fails_when_gpa_below_threshold() {
    let gpa: u32 = 250; // 2.50, below the 3.00 bar
    let salt: Field = 7;
    let holder: Field = 9;
    let attrs = std::hash::pedersen_hash([gpa as Field, salt, holder]);
    main(gpa, salt, holder, 300, attrs, 1, 2);
}

#[test(should_fail)]
fn fails_when_attrs_hash_mismatches() {
    // Honest gpa, but the attrs_hash supplied does not match the witness;
    // this is what stops a prover from forging a witness for a different
    // attested credential.
    let gpa: u32 = 342;
    let salt: Field = 7;
    let holder: Field = 9;
    let wrong_attrs: Field = 0x1234abcd;
    main(gpa, salt, holder, 300, wrong_attrs, 1, 2);
}

#[test(should_fail)]
fn fails_when_gpa_above_max() {
    // Out-of-range GPA - 5.00 is not a valid grade.
    let gpa: u32 = 500;
    let salt: Field = 7;
    let holder: Field = 9;
    let attrs = std::hash::pedersen_hash([gpa as Field, salt, holder]);
    main(gpa, salt, holder, 300, attrs, 1, 2);
}
