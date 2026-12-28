# attest

Seals `blood test --json` output into deterministic, independently re-verifiable evidence
bundles, with pluggable GDPR/PCI control mappings, a sealed allowed-outcome policy and
optional signing. Built for audit evidence, not for certification claims.

Part of the pure-Blood Skaldsaga ecosystem. License: MIT (see LICENSE).

Status: pre-alpha v0.5.1, bundle format v1. Format contract, control-mapping schema and threat
model: [`docs/bundle-format.md`](docs/bundle-format.md).

## Use

```sh
# run the fixed evidence command (blood test --json) and seal what it printed
blood run attest.main -- run . /tmp/self.bundle.json --catalog catalog/starter.json

# or seal output recorded elsewhere
cd fixtures/sample && BLOOD_NO_VERDICT_CACHE=1 blood test --json > /tmp/raw.json
cd ../.. && blood run attest.main -- seal fixtures/sample /tmp/raw.json /tmp/bundle.json --command="blood test --json"

# verify the bundle alone: no run, no source tree, no network; exit 0 verified, 1 rejected
blood run attest.main -- verify /tmp/self.bundle.json

# optional signing: a 64-hex ed25519 seed, never on the command line
ATTEST_SIGN_KEY=$(cat ~/.config/attest/key.hex) \
  blood run attest.main -- run . /tmp/signed.bundle.json --catalog=catalog/starter.json
```

`--policy standard|strict|tolerant` decides whether documented skips and flaky replays may
still read `pass`. `--catalog PATH` (or `--catalog=PATH`) maps tests to controls from any
catalog file; swapping it changes only the sealed mapping, not the evidence, and gaps stay
visible in the report.

## Layout

| File | Owns |
|---|---|
| `format.blood` | bundle/entry model, hash chain, sealed payload structs |
| `evidence.blood` | `blood test --json` -> index, allowed outcomes, policy evaluation |
| `controls.blood` | catalog schema, control mapping, coverage/gap summary |
| `seal.blood` | facts -> bundle, source-tree and lockfile digests, environment facts |
| `verify.blood` | independent re-verification report |
| `sign.blood` | optional ed25519 signer behind one call |
| `main.blood` | `attest run` / `attest seal` / `attest verify` CLI |
| `catalog/starter.json` | 26 GDPR/PCI DSS 4.0 controls, 8 mapped to this suite, 18 declared gaps; copy and extend |
| `catalog/example-minimal.json` | two-control catalog showing that swapping catalogs changes only the mapping |

Everything is plain Blood with `std` only: no dependencies, no FFI, no non-Blood code.

## Check locally

```sh
blood check && blood test && blood lint
./ci.sh   # the same, then seal the run with attest and verify the bundle
tools/regen-golden.sh   # regenerate the checked-in golden bundles after a format change
```

`fixtures/` holds the tiny recording packages, the raw `blood test --json` fixtures and two
golden bundles of this repository's own suite that the tests verify. Toolchain: Blood 0.0.25
(pinned in `package.blood`).
