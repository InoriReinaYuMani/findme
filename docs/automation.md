# Automated iOS Development Flow

This repository is set up for a low-cost issue-to-TestFlight workflow:

1. Create a GitHub Issue with clear acceptance criteria.
2. Ask Codex Free to implement the issue on a branch and open a PR.
3. GitHub Actions runs XcodeGen, SwiftLint, Swift Package tests, and a simulator-generic Xcode app build.
4. Ask Claude Free to review the PR diff and CI output.
5. Merge after approval and green CI.
6. Run the `TestFlight` workflow manually when you want to distribute a build.

## Cloud-only development (no local Mac required)

Create a branch and pull request on GitHub (or use a cloud coding agent). GitHub Actions CI uses `macos-15` with the installed Xcode 26.3 selected explicitly (the default there is Xcode 16.4); the TestFlight job uses `macos-26` with Xcode 26+. Both execute in GitHub-hosted runners, without a developer Mac. The CI workflow runs on pull requests, pushes to `main`, and manually via `workflow_dispatch`.

To distribute a signed build, configure Apple Developer membership, App Store Connect API access, signing credentials, and the GitHub `testflight` environment, then manually run the TestFlight workflow. A successful simulator build alone does not confirm TestFlight uploads will work.

## Optional local tools

- Xcode 26 or newer
- `xcodebuild`
- XcodeGen
- SwiftLint
- Ruby/Bundler
- Fastlane
- GitHub CLI (`gh`)

Run:

```bash
./scripts/bootstrap.sh
```

## Required GitHub settings

Enable branch protection for `main`:

- Require pull request before merging
- Require status checks to pass: `build-test`
- Require conversation resolution
- Disable direct pushes to `main`

Optional labels:

- `feature`
- `bug`
- `codex`
- `needs-review`
- `testflight`

## TestFlight secrets

Create a GitHub Environment named `testflight`, then add these secrets:

- `APP_IDENTIFIER`: bundle identifier, for example `com.example.findme`
- `APP_STORE_CONNECT_KEY_ID`
- `APP_STORE_CONNECT_ISSUER_ID`
- `APP_STORE_CONNECT_API_KEY_P8`: base64 encoded `.p8` key content
- `APP_STORE_CONNECT_TEAM_ID`
- `DEVELOPER_PORTAL_TEAM_ID`

The TestFlight workflow is manual (`workflow_dispatch`) to avoid accidental uploads and unnecessary macOS minutes.

## Apple official MCP

Keep the Apple official Xcode MCP configured on developer machines for future Codex CLI / Claude Code workflows. CI should stay scriptable with XcodeGen, `xcodebuild`, SwiftLint, and Fastlane so it also works without the MCP bridge.


## CI reliability notes

The pull-request workflow uses `macos-15` but pins `DEVELOPER_DIR` to Xcode 26.3 because macOS 26 runners can be delayed by GitHub-hosted runner capacity. It builds with `generic/platform=iOS Simulator` to avoid relying on a named simulator. The TestFlight workflow uses `macos-26`. Both iOS CI and TestFlight check Xcode and the iOS SDK major versions before building. Swift package tests still validate `FindMeCore`; the Xcode step validates that the generated app project builds without requiring code signing.
