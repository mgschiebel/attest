#!/bin/sh
# Regenerate the checked-in golden bundles.
#
# The golden tests assert that the committed recording is green, which makes a naive
# regeneration self-defeating: the run you record is the one where the old golden is
# checked. So the two golden tests are skipped for the first pass, restored, and the
# bundles regenerated once more from a fully green run. The trap restores the test file
# even if a step fails.
set -eu
cd "$(dirname "$0")/.."

tests=pkg/attest/attest_tests.blood
backup=$(mktemp)
cp "$tests" "$backup"
trap 'cp "$backup" "$tests"; rm -f "$backup"' EXIT INT TERM

sed -i '/^test "the checked-in golden bundle still verifies" {/i @skip("golden regeneration")' "$tests"
sed -i '/^test "the signed golden bundle verifies against its documented test key" {/i @skip("golden regeneration")' "$tests"
grep -q 'golden regeneration' "$tests"

sign_key=0707070707070707070707070707070707070707070707070707070707070707
export BLOOD_NO_VERDICT_CACHE=1

blood run attest.cli.main -- run . fixtures/golden/self.bundle.json --catalog catalog/starter.json
ATTEST_SIGN_KEY=$sign_key blood run attest.cli.main -- run . fixtures/golden/self-signed.bundle.json --catalog catalog/starter.json

cp "$backup" "$tests"
blood run attest.cli.main -- run . fixtures/golden/self.bundle.json --catalog catalog/starter.json
ATTEST_SIGN_KEY=$sign_key blood run attest.cli.main -- run . fixtures/golden/self-signed.bundle.json --catalog catalog/starter.json

blood test
