# Working in attest

Pure-Blood deliverable: `.blood` files and `std` only, no dependencies, no FFI, no
hand-written non-Blood application code. Toolchain: Blood 0.0.25 (pinned in
`workspace.blood`). MIT.

Two members: `pkg/attest` is the library (`caps: [.Fs]`, no `main`) and `pkg/cli` is the
CLI (`attest.cli.main`, needs Process). Keep host-side concerns in the CLI; a consumer must
never need to grant `.Process` to use the engine.

## Before you change anything

Read `docs/bundle-format.md`. The bundle format is a contract: changing a payload, the
chain preimage, the entry set or the outcome vocabulary needs a format version bump and a
regenerated golden bundle.

## The rules this project exists to enforce

1. Never weaken an assertion, delete a test, skip a security check or use any `--update`
   path to reach green. Fixes and new tests are separate, reviewed changes.
2. Report the exact command, exit code and failure text. A sealed `failed`, `blocked`,
   `skipped-with-reason`, `flaky` or `not_run` is a legitimate result; a faked pass is not.
3. Do not claim a passing state without a bundle that `attest verify` accepts.
4. A control with no test stays a declared gap. Never map a control to a test that does
   not actually exercise it.
5. Evidence, never certification: no wording that implies a framework audit passed.

## Check locally

```sh
blood check && blood test && blood lint
./ci/check.sh   # check, test, lint, then seal and verify the run itself
blood run attest.cli.main -- verify fixtures/golden/self.bundle.json
```

Regenerating the golden bundles is a bootstrap: the golden tests assert the committed
recording is green, so `ci/regen-golden.sh` skips those two tests for a first pass,
restores them, generates again from the green run, and ends with `blood test`. Use it
instead of editing the test file by hand; it restores the file even when a step fails.
