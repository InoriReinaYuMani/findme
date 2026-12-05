#!/usr/bin/env bash
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
for path in AGENTS.md docs/agent-harness.md docs/automation.md scripts/ci-local.sh; do
  if [[ ! -s "$path" ]]; then
    printf 'Required harness file missing or empty: %s\n' "$path" >&2
    exit 1
  fi
done
# Narrow filename check, not a comprehensive secret scanner.
while IFS= read -r -d '' path; do
  name="${path##*/}"
  case "$name" in
    *.p8|*.p12|*.mobileprovision|service-account.json|serviceAccountKey.json|.env|.env.local|.env.production)
      printf 'Potential credential or signing asset tracked: %s\n' "$path" >&2
      exit 1
      ;;
  esac
done < <(git ls-files -z)
printf 'Harness baseline checks passed.\n'
