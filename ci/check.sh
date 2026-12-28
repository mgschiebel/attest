#!/bin/sh
# Local CI: the only CI this project has (no GitHub Actions). It ends by sealing the
# run with attest itself, so the evidence travels with the commit it describes.
set -eu
cd "$(dirname "$0")/.."
mkdir -p target/ci
blood check
blood test
blood lint
BLOOD_NO_VERDICT_CACHE=1 blood run attest.cli.main -- run . target/ci/self.bundle.json --catalog catalog/starter.json
blood run attest.cli.main -- verify target/ci/self.bundle.json
