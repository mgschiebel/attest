# Attest sealed bundle format v1

*Status: pre-alpha, format v1. Sealed bundles are the audit evidence this project
produces; treat the rules below as the contract, not the current implementation. v0 was an
internal pre-release layout with five entries and no control mapping; it is superseded and
never shipped.*

`attest` turns one `blood test --json` run into a sealed bundle: a JSON document with a hash
chain over the recorded facts, the tool output kept verbatim, a parsed index, a control
mapping and a policy verdict. Anyone can re-verify a bundle from the file alone, and re-run
the tests it names.

## What this proves, and what it does not

A bundle proves that:

- the enclosed `blood test --json` text is byte-for-byte the text that was sealed, because
  it is hashed inside the chain;
- the parsed index, the control mapping and the policy verdict follow from that text,
  because a verifier re-derives all three and compares;
- no entry was inserted, dropped, reordered or edited after sealing, because each entry's
  hash covers the previous hash, its kind and its exact payload bytes;
- optionally, who sealed it, if it carries an ed25519 signature over the head.

A bundle does **not** prove, and this format never claims:

- that the source tree or the tests were what the operator declared — the source digest and
  command line are operator-supplied envelope facts, not proof. An auditor compares them
  against the tree they were given;
- that the tests are strong, adequate or honest in intent. That is why allowed outcomes,
  findings, gaps and test-writing goals are part of the format rather than an afterthought;
- regulatory compliance. A control mapping shows coverage, failures and gaps for an
  auditor; it is evidence, never a certification.

Signing is optional. Blood's crypto (`std.crypto`, BLAKE3 in `std.hash`) is pre-alpha and
unaudited, so a signature is additional tamper evidence today, not a legal assurance.
Unsigned bundles are fully supported and verify the same way.

## Evidence source

The single source of truth is the output of

```sh
blood test --json
```

captured verbatim into the bundle's `evidence` payload as `raw`. `attest run` executes
exactly that command; `attest seal` accepts a recorded output instead. Field names and
their meaning are Blood's, not ours. v1 reads:

| Field | Use |
|---|---|
| `route`, `scope`, `generation` | recorded as reported |
| `head`, `evaluated` | source/evaluation hashes reported by the tool |
| `target`, `compiler_hash` | platform and compiler identity of the run |
| `source` | `Default`, `Replay`, ... as reported |
| `requested_engine`, `release`, `guard`, `sanitizer`, `listing` | how the run was framed |
| `picked`, `executed`, `cached`, `passed`, `failed`, `skipped`, `refused`, `omitted`, `ok`, `exit_code` | counts and the tool's own verdict |
| `choices[]` | per-test `name`, `cached`, `replay_passed`, `observation.{stop,seed,rerun,detail}` |
| `exclusions[]` | per-test `name`, `why` (the skip reason) |
| `refusals[]` | per-test `name`, `why` (why the runner refused it) |

Unknown fields are ignored by the reader and preserved inside `raw`, so a newer Blood can
add fields without breaking v1, and nothing it reports is lost. Unknown `stop` values are
recorded as `unknown`, never guessed into a pass.

## Bundle layout

```json
{
  "format": "attest.bundle/v1",
  "hash": "blake3-256",
  "payload_encoding": "std.json-field-order-v0",
  "entries": [
    { "seq": 0, "kind": "header",   "payload": "<canonical json text>", "prev": "", "hash": "<hex>" },
    { "seq": 1, "kind": "subject",  "payload": "...", "prev": "<entry 0 hash>", "hash": "<hex>" },
    { "seq": 2, "kind": "run",      "payload": "...", "prev": "<entry 1 hash>", "hash": "<hex>" },
    { "seq": 3, "kind": "evidence", "payload": "...", "prev": "<entry 2 hash>", "hash": "<hex>" },
    { "seq": 4, "kind": "controls", "payload": "...", "prev": "<entry 3 hash>", "hash": "<hex>" },
    { "seq": 5, "kind": "policy",   "payload": "...", "prev": "<entry 4 hash>", "hash": "<hex>" }
  ],
  "head": "<entry 5 hash>",
  "signature": { "scheme": "none", "public_key": "", "signature": "" }
}
```

Exactly six entries, in this order. A `payload` is a **string** holding the canonical
JSON text of that entry's payload object: the chain hashes the exact bytes written, so
re-encoding a payload can never change what was sealed. Pretty-printing the outer document
is allowed and changes nothing; verification parses it first.

### Payloads

`header`

```json
{ "format": "attest.bundle/v1", "created_at": "<RFC 3339 UTC>", "producer": "attest 0.1.0", "toolchain": "0.0.25" }
```

`created_at` is the seal time, read from the clock once and passed in as data.

`subject`

```json
{ "root": "<operator label>", "files": 2, "source_digest": "<hex>", "lock_digest": "<hex or \"\">" }
```

`source_digest` is a two-level digest: every file in the tree contributes one line
`relpath \t blake3(file bytes) \n`, lines sorted by relative path, hidden entries (`.git`,
`.blood`, any dot-segment) left out, and the digest is blake3 over those lines. It is stable
across machines, wordings and walk orders. `lock_digest` is blake3 of `package.lock`, or `""`
when the subject has none.

`run`

```json
{
  "command": "blood test --json", "compiler": "0.0.25", "env": ["BLOOD_TEST_VM=1"],
  "started_at": "<RFC 3339 UTC>", "finished_at": "<RFC 3339 UTC>", "exit_code": 1
}
```

`compiler` is the one-line `blood --version` that `attest run` observed (for example
`blood 0.0.25 (store vintage #e480e909)`), or the sealer's pinned toolchain when sealing
recorded output. The tool's own `compiler_hash` in the sealed evidence stays the authority,
so this is a readable label, not the check.

`started_at`, `finished_at` and `exit_code` are what `attest run` observed around the child
process (`exit_code` is `128 + signal` when it was killed, `-1` when unknown). They are `""`
and `null` for a bundle sealed from recorded output, because the tool's own output carries
no run timestamps and this format does not invent them. The tool's exit code is in the
sealed evidence either way. `env` holds `KEY=VALUE` facts from a fixed allowlist
(`BLOOD_*` test switches plus `BLOOD_TOOLCHAIN`), sorted, unset keys omitted; no secrets.

`evidence` — the index derived from `raw`, plus the raw text:

```json
{
  "raw": "<blood test --json, verbatim>", "raw_digest": "<hex>",
  "route": "query-v2", "scope": "Workspace", "report_head": "<hex>", "generation": 1,
  "evaluated": "<hex>", "target": "<triple>", "compiler_hash": "<hex>",
  "source": "Default", "requested_engine": "auto", "release": false,
  "guard": "off", "sanitizer": "none", "listing": false,
  "picked": 3, "executed": 3, "cached": 0, "passed": 2, "failed": 1,
  "skipped": 1, "refused": 0, "omitted": 0, "ok": false, "exit_code": 1,
  "tests": [
    { "name": "sample.adds two numbers", "outcome": "passed", "stop": "Complete",
      "seed": "", "rerun": "", "detail": "", "cached": false }
  ]
}
```

`tests` lists `choices[]` in the order reported, then `exclusions[]`, then `refusals[]`.
Each row keeps the tool's own `stop` verbatim beside the mapped `outcome`, and `detail`
holds the failure text or the skip/refusal reason.

`controls` — the catalog mapped onto the index:

```json
{
  "catalog": "attest.starter", "version": "0.1.0",
  "controls": [
    { "id": "GDPR-32.1.d", "framework": "GDPR", "title": "Regular testing of measures",
      "requirement": "Art. 32(1)(d): ...", "tests": ["flipped byte", "dropped entry"],
      "status": "covered",
      "evidence": ["attest.one flipped byte in a sealed entry is rejected=passed"] }
  ]
}
```

The control definitions, their patterns and their results are copied into the bundle, so a
verifier needs neither the catalog file nor the internet. `catalog` and `version` are `""`
when the run was sealed without a catalog: an empty mapping, not a claim of coverage.

`policy` — the verdict sealed with the bundle:

```json
{ "policy": "attest.default/v0", "allow_skips": true, "allow_flaky": false,
  "verdict": "pass", "findings": ["skip-recorded: sample.fetches ...: needs the network"] }
```

### Hash chain

For each entry, with `prev` as the previous entry's hash (`""` for the first):

```
hash = hex(blake3( prev || 0x0A || kind || 0x0A || payload ))
```

All three parts are UTF-8 text and `payload` is the payload string exactly as stored. There
is no trailing separator. `head` names the last entry's hash; the optional signature covers
`head`.

## Determinism

- Entry kinds, order and count are fixed by the format.
- Payload JSON is `std.json.encode` of a struct: field declaration order, no whitespace, no
  maps, no floats. The same facts therefore always seal to the same payload bytes.
- Paths are sorted; environment facts are sorted and allowlisted; controls keep catalog
  order and their evidence keeps index order.
- `created_at` is an input, not a clock read inside the sealer, so re-sealing identical
  facts is byte-identical. The CLI reads the clock once and passes it in.
- Verification never sorts, normalises or re-encodes anything: it recomputes from stored
  bytes.

## Verification

`attest verify <bundle.json>` re-derives everything from the file and prints a report:

```json
{
  "verdict": "verified", "policy_verdict": "pass",
  "chain_ok": true, "head_ok": true, "index_ok": true, "policy_ok": true,
  "signature_ok": true, "signature_scheme": "none",
  "controls_catalog": "attest.starter",
  "controls_summary": "controls=8/26 covered, 0 incomplete, 0 failed, 18 gaps",
  "policy_findings": [],
  "reruns": [],
  "problems": []
}
```

The report also carries what an auditor needs next: the sealed policy findings (why a
verdict is not green, without opening the bundle), the mapping summary (`controls=none` when
the run was sealed without a catalog), and `reruns`, the exact commands that replay every
failed, blocked or flaky case, deduplicated in index order.

Checks, in order (each failure adds a `problem` with a `code`):

1. `format`, `hash`, `encoding` name v1 and its algorithms.
2. `seq` ascending from 0; `prev` names the previous hash; `hash` recomputes from
   `prev`, `kind` and `payload`.
3. `head` names the last entry's hash.
4. Exactly the six entries, in the documented order.
5. `raw_digest` matches blake3 of `raw`; re-deriving the index from `raw` reproduces the
   sealed index exactly; the subject has a 64-hex source digest and a non-zero file count
   (and a 64-hex lock digest when one is named); the envelope names a compiler and
   toolchain, and the sealed output names a compiler hash and target.
6. Re-running the sealed control mapping over the sealed index reproduces every control's
   status and evidence.
7. Re-running the sealed policy over the sealed index reproduces the sealed verdict and
   findings.
8. If `signature.scheme` is `ed25519`: hex lengths, then the signature over the head text.
   `none` is valid and `signature_ok` is true.

A verifier reads untrusted input and never throws on a damaged bundle: a payload that is
not JSON for its kind, sealed raw output that is not `blood test --json`, or a key or
signature that is not hex become `problems` with codes `payload`, `raw` and `signature`, and
the verdict is `rejected`. Sealing is the other way round: output that is not blood json
cannot be sealed at all, so the error happens before a bundle exists.

`verdict` is `verified` only when `problems` is empty. The process exits 0 when verified and
1 when rejected. Honest non-green results (`policy_verdict` of `incomplete` or `fail`) do
not make a bundle unverifiable: they are what a truthful run looks like, and verification
of the *evidence* stays green.

## Allowed outcomes

Every test gets exactly one outcome, and none of them is a euphemism for a pass:

| Outcome | Source | Meaning |
|---|---|---|
| `passed` | `stop: Complete`, not a replay that previously failed | executed and passed |
| `failed` | `stop: Failed` | executed and failed; `detail` and `rerun` say how |
| `blocked` | `refusals[]` | the runner refused to run it (bad filter, compile error, ...) |
| `skipped` | `exclusions[]` | deliberately not run; `detail` is the reason |
| `flaky` | replay of a previously failing case now passes | unstable, seed recorded in `rerun` |
| `not_run` | `observation: null` (listing) | never executed |
| `unknown` | any other `stop` | not understood; never treated as a pass |

`cached: true` marks a test whose verdict the runner reused instead of executing it. That is
valid evidence, but weaker: it is reported, not hidden.

## Policy: what may read green

The policy is sealed with the bundle, so a reader can see which exceptions were accepted.

- **`fail`**: any `failed`, `blocked`, `unknown`, a skip with no reason, a count that
  disagrees with the reported counts, or an `ok` flag that contradicts the counts. A silent
  skip or a trimmed suite cannot be made to look green.
- **`incomplete`**: skips the policy forbids, flaky seeds it forbids, cached verdicts, tests
  that never ran and omitted tests. Honest, documented, and deliberately not green.
- **`pass`**: everything executed and passed, or the only non-passes are exceptions this
  policy accepts (reasoned skips when `allow_skips`, replays when `allow_flaky`). Every
  accepted exception is still named in `findings`.

Policies shipped: `standard` (reasoned skips allowed, flaky not), `strict` (neither),
`tolerant` (both). `attest seal` and `attest run` take `--policy=<name>`; the id and flags
are sealed.

## Control mapping

Controls are **data**, not code: a catalog is a JSON file, and adding a framework needs no
Blood change.

```json
{
  "catalog": "attest.starter",
  "version": "0.1.0",
  "controls": [
    { "id": "GDPR-32.1.d", "framework": "GDPR", "title": "Regular testing of measures",
      "requirement": "Art. 32(1)(d): ...", "tests": ["flipped byte", "dropped entry"] }
  ]
}
```

- `tests` are case-sensitive substrings of the test name, so a control can cover a family of
  tests without copying every name. An empty list is a known gap, and stays visible.
- A control is `failed` if any mapped test is `failed`, `blocked` or `unknown`;
  `incomplete` if a mapped test is `skipped`, `flaky`, `cached` or `not_run`; `covered` only
  when every mapped test actually passed; `not_covered` when nothing matches.
- Control status is independent of the policy verdict on purpose: a green suite with an
  unmapped control reports the gap instead of hiding it.
- `attest seal` and `attest run` take `--catalog <file>` or `--catalog=<file>`; the mapping,
  patterns and results are sealed into the `controls` entry, so a verifier re-derives them
  without the file, and swapping catalogs for the same run is a flag change, not a code
  change.
- Requirement text in a catalog is our paraphrase of the framework's requirement heading,
  written for mapping. The authoritative text is the framework standard, and the bundle
  reproduces whatever the catalog says, so a reader sees the exact wording that was mapped.

`catalog/starter.json` (version 0.7.0) is the starting catalog: 78 controls — 34 across
GDPR (principles and accountability in Arts. 5 and 24, lawfulness in 6, consent in 7,
special categories in 9, data subject rights in 13, 15-18 and 20-22, design and defaults in 25,
processors in 28, records in 30, security and testing in 32, breaches in 33, impact
assessment in 35, the DPO in 37, transfers in 44 and 46) and 44 across PCI DSS 4.0 (Reqs
1-12, including configuration, storage and keys, transit, malware, development, access,
authentication, physical media, logging, testing and change detection, policy, scope,
training, third parties and incident response). 12 are mapped to this repository's own
suite where it really has tests and 66 are declared gaps. It maps this repository's suite,
so sealing an unrelated package against it shows gaps, not coverage — that is the mapping
working, not failing. `catalog/example-minimal.json` is a two-control catalog that shows the
swap: the evidence entry stays byte-identical, only the `controls` entry changes.

Copy either, point the patterns at your tests, and grow it. Gap reporting is the point; a
catalog that covers everything on day one is a catalog nobody checked.

## Test-writing goals (agent-facing)

These rules are the point of the format; the tool exists to make them checkable:

1. Report the exact command, its exit code and its failure text. Never smooth a failure
   into prose.
2. Aim for external-auditor correctness and coverage, not a green run: each control wants
   positive, negative, boundary and failure-path tests, plus an explicit gap report.
3. Never weaken an assertion, delete a test, or skip a security check to reach green. Fixes
   and new tests are separate, reviewed changes.
4. `skipped`, `blocked`, `flaky` and `failed` are legitimate answers when documented with a
   reason. A missing attestation is honest; a faked pass is not.
5. Do not claim a passing state without a sealed bundle that a verifier accepts.

## The CLI

The CLI is `attest.cli.main`; the engine is the `attest` library, which needs only `.Fs`.

```sh
# run the fixed evidence command in a package and seal the result
blood run attest.cli.main -- run <dir> <bundle.json> [--policy standard|strict|tolerant] [--catalog PATH] [--timeout SEC]

# seal output that was recorded elsewhere
blood run attest.cli.main -- seal <dir> <raw.json> <bundle.json> [--command CMD] [--policy ...] [--catalog PATH]

# re-verify from the file alone; exit 0 verified, 1 rejected
blood run attest.cli.main -- verify <bundle.json>
```

Every value flag takes both forms (`--catalog PATH` and `--catalog=PATH`). `attest run`
executes `blood test --json` from `PATH` with `<dir>` as the working directory,
captures stdout as the evidence and records the observed start time, finish time, exit code
and `blood --version`. `--timeout SEC` (default 1800, `0` for none) kills a run that outlives
its budget; a timed-out run fails loudly and seals nothing, because partial stdout is not
evidence. stderr is not evidence: the tool's contract puts the report on stdout. A non-zero test
exit is sealed, not treated as a tool failure; an unparseable stdout is an error.
Set `ATTEST_SIGN_KEY` to a 64-hex ed25519 seed to sign.

## Reproducing the fixtures

`fixtures/raw/*.json` are real `blood test --json` recordings from the tiny packages in
`fixtures/sample` and `fixtures/sample-fail`:

| File | Run |
|---|---|
| `test-json-pass.json` | `BLOOD_NO_VERDICT_CACHE=1 blood test --json` in `fixtures/sample` (2 passed, 1 skipped) |
| `test-json-fail.json` | `BLOOD_NO_VERDICT_CACHE=1 blood test --json` in `fixtures/sample-fail` (1 failed) |
| `test-json-refused.json` | `blood test --json -k 'no such test'` in `fixtures/sample` (1 refused) |
| `test-json-flaky-replay.json` | a seeded failure (`assert seed != 2`) replayed with `--replay bt1_...` after the test was fixed; the two source states differ, so the package is not checked in |

`test-json-flaky-replay.json` shows the runner's own flaky signal: `replay_passed: true`
and `stop: Complete` together mean "this case failed before and passes on replay".

`fixtures/golden/self.bundle.json` and `self-signed.bundle.json` are `attest run` recordings
of this repository's own suite, sealed with the starter catalog (unsigned, and signed with
the documented test key `0707...07`). The recorded mapping is 12/78 covered with 66 declared
gaps: what this repository tests, and what it does not. They are checked in so the format's stability across
sessions is itself tested:

```sh
blood run attest.cli.main -- verify fixtures/golden/self.bundle.json
BLOOD_NO_VERDICT_CACHE=1 blood run attest.cli.main -- run . /tmp/self.bundle.json --catalog catalog/starter.json
```

## Versioning

The format id is `attest.bundle/v1`. Any change to the preimage, the entry set, a payload's
fields or the outcome vocabulary bumps it (`v2`), and verifiers keep reading `v1` bundles as
long as they claim to. Adding a field to an existing payload is also a version bump: a
strict verifier compares re-derived payloads, so silent additions would read as tampering.
