# attest

Seals `blood test --json` output into deterministic, independently re-verifiable evidence
bundles, with a sealed allowed-outcome policy and optional signing. Built for audit
evidence (GDPR, PCI and similar frameworks), not for certification claims.

Part of the pure-Blood Skaldsaga ecosystem. License: MIT (see LICENSE).

Status: pre-alpha, bundle format v0. Format contract and threat model:
[`docs/bundle-format.md`](docs/bundle-format.md).

## Use

```sh
# recreate the evidence source
cd fixtures/sample && BLOOD_NO_VERDICT_CACHE=1 blood test --json > /tmp/raw.json

# seal it, then verify the bundle alone (no run, no source tree, no network)
blood run attest.main -- seal fixtures/sample /tmp/raw.json /tmp/bundle.json --command="blood test --json"
blood run attest.main -- verify /tmp/bundle.json

# optional signing: a 64-hex ed25519 seed, never on the command line
ATTEST_SIGN_KEY=$(cat ~/.config/attest/key.hex) \
  blood run attest.main -- seal fixtures/sample /tmp/raw.json /tmp/bundle.json
```

`--policy=standard|strict|tolerant` decides whether documented skips and flaky replays may
still read `pass`. `verify` exits 0 when verified and 1 when rejected.

## Layout

| File | Owns |
|---|---|
| `format.blood` | bundle/entry model, hash chain, sealed payload structs |
| `evidence.blood` | `blood test --json` -> index, allowed outcomes, policy evaluation |
| `seal.blood` | facts -> bundle, source-tree and lockfile digests, environment facts |
| `verify.blood` | independent re-verification report |
| `sign.blood` | optional ed25519 signer behind one call |
| `main.blood` | `attest seal` / `attest verify` CLI |

Everything is plain Blood with `std` only: no dependencies, no FFI, no non-Blood code.

## Check locally

```sh
blood check && blood test && blood lint
```

`fixtures/` holds the tiny recording packages, the raw `blood test --json` fixtures and one
golden bundle that the tests verify. Toolchain: Blood 0.0.25 (pinned in `package.blood`).
