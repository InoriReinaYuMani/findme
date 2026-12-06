#!/usr/bin/env bash
set -euo pipefail

bash scripts/check-agent-harness.sh
bash scripts/test-agent-harness.sh

xcodegen generate
swiftlint lint --strict
swift test
xcodebuild build \
  -scheme "${SCHEME:-FindMe}" \
  -destination "${DESTINATION:-generic/platform=iOS Simulator}" \
  CODE_SIGNING_ALLOWED=NO
