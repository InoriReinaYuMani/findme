#!/usr/bin/env bash
set -euo pipefail
root="$(git rev-parse --show-toplevel)"
fixture="$(mktemp -d)"
trap 'rm -rf "$fixture"' EXIT
cd "$fixture"
git init -q
mkdir -p docs scripts
cp "$root/scripts/check-agent-harness.sh" scripts/
for file in AGENTS.md docs/agent-harness.md docs/automation.md scripts/ci-local.sh; do
  printf "fixture\n" > "$file"
done
git add .
check() { bash scripts/check-agent-harness.sh; }
expect_failure() {
  local output
  if output="$(check 2>&1)"; then
    printf "Expected failure: %s\n" "$1" >&2; exit 1
  fi
  if [[ "$output" != *"$1"* ]]; then
    printf "Unexpected failure: %s\n" "$output" >&2; exit 1
  fi
}
check
rm AGENTS.md
expect_failure "Required harness file missing or empty: AGENTS.md"
printf "fixture\n" > AGENTS.md
printf "" > docs/agent-harness.md
expect_failure "Required harness file missing or empty: docs/agent-harness.md"
printf "fixture\n" > docs/agent-harness.md
mkdir -p "test files"
printf "synthetic placeholder\n" > "test files/dummy.p8"
check
git add "test files/dummy.p8"
expect_failure "Potential credential or signing asset tracked: test files/dummy.p8"
git rm -f "test files/dummy.p8" >/dev/null
printf "synthetic placeholder\n" > .env.production
git add .env.production
expect_failure "Potential credential or signing asset tracked: .env.production"
git rm -f .env.production >/dev/null
check
printf "Harness regression tests passed.\n"
