# SwiftyCitizen

## Repository Status

- The project is an iOS app built with Swift and SwiftUI.
- The repository now includes the product and engineering plan, design docs, and the current implementation status under `docs/plan/`.
- Do not assume a build scheme, simulator destination, deployment target, dependency manager, or test command without checking the active project files and current docs.
- `.atl/skill-registry.md` is generated metadata; do not edit it manually.

## Project Skills

- `skills/xcode27-accessibility/SKILL.md` — accessibility testing with Xcode 27 / Device Hub (terminal + simulator). Load before any build/test/simulator/device work, or when the user mentions VoiceOver, Dynamic Type, contrast, `simctl`, `devicectl`, `performAccessibilityAudit`, or "testar accesibilidad por terminal/simulador". Details: `references/commands.md` and `references/gotchas.md`.
- `skills/odd-plan-audit/SKILL.md` — audit an ODD feature plan (`odd/tasks/<feature>.md`) against the 9 ODD criteria. Always asks first whether the audit runs sequentially or in parallel. Read-only; does not modify the plan.

## Git hooks (GGA)

The `pre-commit` hook used to run `gga run` (Gentleman Guardian Angel AI code review) and **aborted the commit if it failed**. The repo intentionally has **no GGA provider configured**, so the hook always failed and blocked commits. It is now **disabled** — `.git/hooks/pre-commit` just runs `exit 0` with a comment explaining how to re-enable it (`gga run || exit 1`). Do not try to configure a GGA provider; the build and unit tests are the real gate. Commits work normally now, no `--no-verify` needed.

## Start Here for the Next Session

Before writing code, review the working plan and the current state of the project in this order:

1. `docs/plan/current-status.md` — current implementation status and the next slice.
2. `docs/plan/product-plan.md` — product phases, scope, and transition rules.
3. `docs/plan/uscis-test-rules.md` — authoritative USCIS rules and configuration boundaries.
4. `docs/plan/screen-inventory.md` — screen responsibilities and the first-release scope.
5. `docs/plan/phase-0.5-design-spec.md` — design intent and interaction rules.
6. `docs/plan/phase-0.5-user-checklist.md` — pending design handoff items.
7. `docs/plan/design-tools.md` — selected design tooling and constraints.
8. `docs/audit/code-and-architecture-audit.md` — active engineering-hygiene audit and its roadmap (items 1–4 below). This is a working note; delete it once all four items are done.

Use these documents as the default source of truth. Do not start from a blank slate or from assumptions about the product direction. Follow the current phase boundary and continue from the latest documented slice.

## Active Engineering-Hygiene Roadmap

`docs/audit/code-and-architecture-audit.md` tracks four cross-cutting items (moving `StudySession.resumeState()` out of the `@Model`, thin tests for the untested core, deferred mock-test findings, accessibility device review — deferred to LAST, hardware-dependent and lowest priority). Work these in order and delete the audit file once all four are complete.

## Architecture Documentation

`docs/architecture/` is the implementation documentation library: how flows, persistence, content, and dependencies actually work in the code. Read `docs/architecture/README.md` first for the map and reading order.

When a task changes behavior in a covered area, update the matching architecture document in the same work unit as the code:

- Screen flow, navigation, or interaction changes → the relevant `flow-*.md`.
- SwiftData models, schema, or migration → `data-and-persistence.md`.
- Question banks, loader, or validation → `content-pipeline.md`.
- New files, new dependencies, or new layer rules → `dependencies.md` (including the file-level dependency table).
- Root/entry/tab changes → `app-overview.md`.

Never let a pure domain file (which must stay `import Foundation` only) import SwiftUI or SwiftData; that is a design-review trigger, not a documentation update.

## Localization

- User-facing strings live in `SwiftyCitizen/Localizable.xcstrings` (Xcode String Catalog). The source language is English.
- Add or edit a string by its key: set the `value` under `localizations.en.stringUnit`. Only `en` is populated today; keep new keys English-only unless the user asks for more languages.
- Reference strings in code with `LocalizedStringKey` (`Text("key")`, `Section("key")`, `LabeledContent("labelKey", value: ...)`, `Picker("key", ...)`). The key is the stable identifier; the catalog holds the copy.
- Key naming convention: prefix by feature/area (e.g. `config*` for configuration screens, `study*`, `mocktest*`). Never reuse a key for different copy — keys are identifiers, not temporary labels.
- In-view notes/instructions also live in the catalog (e.g. `configFilingDateNote`, `configTestVersionNote`) and render as `.font(.footnote).foregroundStyle(palette.dimmed)`.

## Working Rules

- Inspect the repository before making implementation decisions. Follow the conventions established by the first Xcode or Swift package files added here.
- Keep changes focused and avoid introducing dependencies or architecture until the project structure and product requirements are known.
- When adding the Xcode project, document the verified build and test commands here and add a concise project README if one does not exist.
- Prefer SwiftUI-native patterns and the project’s established state-management approach once those are defined.
- Place tests in the project’s established test target and run the narrowest relevant test command before broader validation.
- Preserve user changes and do not remove generated or local configuration without confirming its purpose.

### DemoSeeder (UI-test data path)

`App/DemoSeeder.swift` (`DemoSeeder.seedIfNeeded(in:)`) seeds a demo 2008 configuration that bypasses onboarding. It is wired at `SwiftyCitizenApp.swift` behind the `#if FILL_USER_DATA` compile flag, so it is inert in release builds and only activates when that flag is defined — the dev backdoor for reaching post-onboarding screens in UI tests. Do not remove it or change its compile-gating.

### Dynamic official answers data

`data/official-answers.json` is a curated runtime data file at the repo root, deliberately OUTSIDE the Xcode project (not bundled). The app fetches it from raw.githubusercontent.com with a local cache and falls back to the bank placeholder text when unavailable. `scripts/update-official-answers.py` + the weekly `.github/workflows/update-official-answers.yml` refresh it from public sources and open a review PR (never auto-merge). Prefer fixing the updater over hand-editing the JSON; any hand edit must carry a verified `verifiedAt`.

### Phase Transition Review

- At the end of every phase, review the next planned phase before starting it.
- Use the completed phase's results, discoveries, risks, and implementation changes to update the next phase's scope, acceptance criteria, dependencies, and checklist.
- Add any missing requirements, edge cases, tests, documentation, or design decisions discovered during the completed phase.
- Do not begin the next phase until this review is recorded in the relevant plan or phase artifact.

## Validation

You can build, test, and run the project **without Xcode open** — `xcodebuild` and `simctl` run headlessly from the terminal, and `./run-simulator.sh` opens DeviceHub for you.

Verified commands (Xcode 27, deployment target iOS 27.0, simulator iPhone 18 Pro):

- Build: `xcodebuild build -project SwiftyCitizen.xcodeproj -scheme SwiftyCitizen -destination 'platform=iOS Simulator,id=44F7002B-4EA7-486B-980E-6CCCA354438D'`
- Tests: `xcodebuild test -project SwiftyCitizen.xcodeproj -scheme SwiftyCitizen -destination 'platform=iOS Simulator,id=44F7002B-4EA7-486B-980E-6CCCA354438D' -parallel-testing-enabled NO -only-testing:SwiftyCitizenTests`
- Run on simulator: `./run-simulator.sh` — builds, installs and launches on a booted iPhone (else boots iPhone 17e), then opens DeviceHub. Note: Xcode 27 replaced the Simulator app with DeviceHub (`/Applications/Xcode.app/Contents/Applications/DeviceHub.app`); open it with `open -a DeviceHub`. `simctl` still drives the simulator runtime.

The app uses `PBXFileSystemSynchronizedRootGroup`, so new `.swift` files under `SwiftyCitizen/` and `SwiftyCitizenTests/` are picked up automatically; do not edit `project.pbxproj` manually.