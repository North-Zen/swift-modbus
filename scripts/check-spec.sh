#!/usr/bin/env bash
# Traceability check (IF1010 / ISO 29148): every requirement ID in SPEC.md MUST appear in a test name,
# and every ID used in a test name MUST exist in SPEC.md.
set -euo pipefail
cd "$(dirname "$0")/.."
spec=$(grep -oE '^\| REQ-[A-Z]+-[0-9]+' SPEC.md | grep -oE 'REQ-[A-Z]+-[0-9]+' | sort -u)
tests=$(grep -rhoE '@Test\("[^"]*"' Tests | grep -oE 'REQ-[A-Z]+-[0-9]+' | sort -u)
untested=$(comm -23 <(echo "$spec") <(echo "$tests"))
orphan=$(comm -13 <(echo "$spec") <(echo "$tests"))
[ -z "$untested" ] || { echo "In SPEC.md but no test:"; echo "$untested"; }
[ -z "$orphan" ]   || { echo "In tests but not in SPEC.md:"; echo "$orphan"; }
[ -z "$untested$orphan" ] || exit 1
echo "spec OK: $(echo "$spec" | wc -l | tr -d ' ') requirements, all traced to tests"
