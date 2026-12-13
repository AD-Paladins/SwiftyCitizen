# CI Standard

How continuous integration works in this repository, what each gate enforces,
and why. Mirrors the hardened CI of `AD-Paladins/FolderSizeVisualizer`,
adapted to an iOS-only Xcode project.

## Workflow

`.github/workflows/swift.yml` runs on pushes and pull requests to `main` with
four jobs:

| Job | Runner | Gate |
|---|---|---|
| `Build` | `xcode-27` | app scheme compiles for `generic/platform=iOS Simulator` |
| `Lint` | `macos-26` | ratchet: swift-format violations only on lines changed vs the base ref (PRs only) |
| `Docs lint` | `macos-26` | `markdownlint-cli2 "docs/**/*.md"` must be clean (blocking) |
| `Test` | `xcode-27` | unit suite `SwiftyCitizenTests` on an available iPhone simulator |

Runner policy: pin the latest **stable major** images (`xcode-27`, `macos-26`),
never the floating `macos-latest`; Xcode-based images pair one Xcode major with
its matching OS. Bump the labels when a new major image goes GA; Dependabot
does not track runner labels.

Both third-party actions are SHA-pinned (`actions/checkout` v7.0.1,
`actions/cache` v6.1.0) per repo supply-chain convention; Dependabot
(`.github/dependabot.yml`, `github-actions` ecosystem, weekly) keeps the pins
current. The workflow declares `permissions: contents: read` and a per-ref
`concurrency` group that cancels superseded runs.

## Why the Test job has a single image

The app deploys to **iOS 27.0**. The iOS 27 simulator runtime ships only with
the Xcode 27 image, so a previous-major row (`macos-26` / Xcode 26) could not
install the app at all. FolderSizeVisualizer's two-image matrix is macOS-app
specific; here it would be theater, so `Test` runs on `xcode-27` only.

UI tests (`SwiftyCitizenUITests`) stay out of CI: they need a booted simulator
and are flaky under load. The unit suite is the gate; UI/accessibility testing
lives in the local Xcode 27 / Device Hub workflow (`skills/xcode27-accessibility`).

## Lint ratchet and `.swift-format`

`scripts/lint-changed.sh` lints only lines added or changed against the base
ref, so pre-existing formatting drift never blocks a PR; a full reformat is a
separate, explicit decision. `.swift-format` sets 4-space indentation because
the repo is written in 4 spaces and swift-format defaults to 2.

The script binds the `RANGES` environment variable to `awk`, not to `xcrun`
(an assignment prefix binds only to the first command), and passes ranges
through `ENVIRON` because `awk -v` rejects embedded newlines. Both were real
false-pass bugs found in FolderSizeVisualizer; do not "simplify" them.

Run the ratchet **after committing**: it diffs `base...HEAD`, so an uncommitted
tree yields a false green.

## Docs lint configuration (`.markdownlint.jsonc`)

- `MD013` (line-length) off: prose in this tree is long-line by design.
- `MD060` (table-column-style) off: table style is not a house rule here, and
  much of `docs/openspec/changes/archive/` are historical snapshots that must
  not be reformatted. (FolderSizeVisualizer keeps the rule at default `any`
  with the same intent; markdownlint v0.42's default enforces an inferred
  style, so it is disabled explicitly here.)
- `MD024` (no-duplicate-heading) `siblings_only`: repeated scenario/section
  names under different parents are legitimate in specs.

The tree was brought to **zero violations across 50 files** before the gate
was made blocking, so the gate starts green (same order of operations as
FolderSizeVisualizer PR #30).

## Dependabot scope

No Swift Package Manager manifests exist yet, so the only tracked ecosystem is
`github-actions`. If a manifest appears (SPM, CocoaPods, etc.), add its
ecosystem to `.github/dependabot.yml`.

## Branch protection

Applied to `main` after the first hardened-CI merge: required status checks
`Build`, `Lint`, `Docs lint`, `Test`; required conversation resolution;
force-push and branch deletions disabled; `enforce_admins` off as the
maintainer escape hatch; `delete_branch_on_merge` enabled. (A PUT to the
protection endpoint requires the complete object — omitted fields such as
`required_pull_request_reviews` and `restrictions` must be sent explicitly as
`null`, or GitHub answers HTTP 422.)

## Deliberately absent (with reasons)

- **UI tests in CI**: simulator boot + flakiness; covered by the local
  accessibility workflow instead.
- **Coverage upload**: no consumer; enabling it is a separate decision.
- **Warnings-as-errors**: not yet enabled in this project; FolderSizeVisualizer
  enabled it per target after measuring and clearing the diagnostics. Candidate
  next step here once the diagnostic count is known.
- **Tag-driven release workflow**: releases are manual here for now; the
  FolderSizeVisualizer `release.yml` (tag → build → zip → GitHub Release) is
  the reference design when this project wants one.
