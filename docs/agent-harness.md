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

## Opt-in local agent pilot

`scripts/agent-loop.py` is a limited implementation/repair controller, not an installed service. A trusted operator or orchestration client can invoke `python3 -B scripts/agent-loop.py /path/to/approved-task.md --execute` in a clean disposable checkout on a current Mac with Python 3, Xcode tooling, a trusted origin and Codex CLI already installed and authenticated. Inspect authentication, existing PRs and usage limits before starting. Do not use production credentials or enable a paid API without authorization. The task file stays outside the repository; use synthetic inputs only. The controller fetches main, requires it to be an ancestor of the working branch, reads rules from both commits, runs baseline verification, invokes Codex with workspace-write, and runs local verification after each implementation/repair. It stops after three repairs, an agent error, or a detected branch/HEAD/scope change. It does not commit, push, merge, or deploy. Only Swift source and test file changes are accepted; policy/configuration changes need a separate reviewed task. Test output sent back to Codex is diagnostic context and may contain untrusted text; run only in an isolated environment with no sensitive application data. Logs are temporary and removed at exit. Scope checks are defense in depth, not a security sandbox; independent diff review and GitHub CI are still required, including review for weakened tests. The mock unit tests run without an AI account or API calls. Actual authenticated Codex execution, Mac provisioning, prompt-to-run transport, independent review and PR submission remain unverified integration work.

Official CLI reference: https://developers.openai.com/codex/noninteractive and https://developers.openai.com/codex/auth.
