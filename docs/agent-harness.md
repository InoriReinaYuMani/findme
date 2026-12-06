# FindMe agent harness v1

## Shared entry point

The root AGENTS.md is the canonical development guide. Codex uses its repository instructions discovery; a dedicated ChatGPT project should be configured to fetch AGENTS.md from the trusted base and relevant working branch at the start of each FindMe development task and when changing branches. Ordinary conversation does not require this retrieval. Project instructions are configured separately from this repository. Repository guidance does not grant tool permissions or override host security requirements.

## Development loop

1. Inspect relevant code, branch, open PRs and the current instructions.
2. Establish testable acceptance criteria and record assumptions.
3. Use a task branch and make the smallest complete change, adding tests where behavior changes.
4. Run the existing CI script or GitHub Actions. Inspect lint, Swift tests and unsigned simulator build results for the latest commit. Diagnose failures before retrying; stop and report unresolved failures after three repair attempts.
5. Review the diff, including location privacy and regressions. Use synthetic test data and keep credentials out of source control.
6. Report the PR link, verified checks, changed files and remaining work.

## Mechanical controls

Keep the existing build-test job. Add a harness baseline check for required files and common credential filenames. This is a limited check, not proof that an agent has read the instructions or a comprehensive secrets scanner.

Configure main branch rules separately to require PRs and successful build-test checks, where supported. Keep TestFlight manual until signing and release configuration have been verified. Separate staging and production credentials and use environment protection where available.

## Rollout status

This document is the initial operating guide. Agent runtime orchestration, automatic repair, branch protection, ChatGPT project configuration, staging deployment and signing must be implemented or verified separately before claiming end-to-end autonomy.

## Portability and regression checks

The candidate [shared development guide](shared-agent-rules.md) is staged here until a separate shared-rules repository is provisioned. It does not replace AGENTS.md. Both CI and the local CI entry point run `bash scripts/test-agent-harness.sh` to verify that missing or empty required files and selected tracked credential filenames are rejected, while clean fixtures and untracked placeholders pass. These tests do not prove agent compliance or detect all secrets.
