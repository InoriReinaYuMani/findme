# FindMe agent instructions

Read this file before changing the repository. For the execution and approval policy, read [docs/agent-harness.md](docs/agent-harness.md); for CI and release setup, read [docs/automation.md](docs/automation.md).

- Preserve the existing SwiftUI app, FindMeCore package, XcodeGen configuration and CI unless the task requires a change. Do not overwrite unrelated work.
- Inspect the current branch, open PRs and relevant code before making changes; do not duplicate pending work.
- Translate each requested change into testable acceptance criteria. Keep changes small and use a task branch and pull request; never push directly to main.
- Add or update tests for behavior changes. Run `bash scripts/ci-local.sh` on a suitable Mac or use GitHub Actions. Read actual check results for the latest commit; never report unrun checks as passing.
- On failure, inspect logs, fix the root cause and retry up to three repair attempts per task; then report the blocker. Never disable tests, weaken checks, or change this policy merely to get a green result.
- Treat location data, credentials and signing assets as sensitive. Use synthetic test data; do not log precise real locations or passphrases. Never commit secrets or broaden Firebase access rules to bypass tests.
- Automated work may prepare changes and run non-production tests. Production deployment, paid services, permission changes, signing/credential changes and destructive operations require explicit authorization. Do not bypass required approvals.
- At completion report changed files, test outcomes, PR link, remaining limitations and any required user decision. Update relevant repository documentation when behavior or workflow changes.
