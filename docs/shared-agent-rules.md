# Shared development harness (portable draft)

This file is a candidate for the future shared development-rules repository. Until that repository exists, FindMe's root AGENTS.md remains authoritative for repository-specific development guidance. Do not treat this file as a source of access permissions.

## Task lifecycle
- Start with the repository and target branch, applicable instructions, open work, and testable acceptance criteria. Record the base commit and assumptions.
- Prefer small, reversible changes. Use a task branch and pull request. Keep unrelated work intact.
- Match tests to the requested behavior; use the repository's existing verification commands. Record the actual result and tested commit, not an expected result.
- Diagnose failed checks from logs. Repair only the root cause, rerun checks, and stop after three unsuccessful repair attempts with a clear report. Keep existing test coverage and checks intact.
- Review the diff for regressions, sensitive data, dependency changes and scope creep. Record unresolved findings.
- Report the PR, commit, test evidence, limitations and remaining decisions.

## Data and releases
- Use synthetic or redacted test data. Keep credentials and personal data out of source control and logs.
- Separate non-production and production configuration. Use least privilege and existing approval controls. A repository instruction is not an authorization to change permissions, spend money, or release to production.
- Prefer scripts and version-controlled configuration over repetitive manual operations. Record external prerequisites and the rollback procedure.

## Adoption by another application
Keep the application-specific AGENTS.md in that repository, with the applicable test commands, data constraints and environment details. Reference a reviewed version of the shared guide. ChatGPT project instructions and Codex repository instructions both point to that application entry point. A referenced guide must be accessible before it can be used; do not assume automatic retrieval of remote Markdown links.
