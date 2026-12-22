# Official Answers Manual

How to use — and how the code implements — the official-answers feature set:
the dynamic snapshot download, the Settings sync-status surface, the manual
override management screen, the `SwiftyCitizenNetworking` package, and the CI
gate that keeps the package boundary honest.

- **Part 1** is for app users: everything is reachable from the app UI.
- **Part 2** is for developers: architecture, APIs, local commands, CI.

The 17 questions covered here are the entries across the 2008 and 2025 banks
that ship official placeholder text (for example *"Answers will vary. Visit
uscis.gov/citizenship/testupdates for the official answer."*) instead of a
fixed answer: 8 jurisdiction-dependent (governor, capital, …) and 9 national
(president, vice president, senators, …). They are resolved at display and
grading time, never baked into the banks.

## Part 1 — User guide

### 1.1 Check the sync status

Open **Settings** (gear icon on the Home screen) and find the
**Official answers** section. It shows:

| Status line | Meaning |
| --- | --- |
| Checking for updates… | The first fetch of the app session has not completed yet. |
| Up to date | The latest snapshot downloaded and validated successfully. |
| Offline — showing the saved copy | The fetch failed; the app is serving its cached copy. |
| Unavailable — questions keep official placeholder text | The fetch failed and no cache exists. |

When data exists, the section also shows the snapshot **Last updated** date.

### 1.2 Update the official answers

Tap **Update now** (it shows **Updating…** while working). The app downloads
the curated snapshot from the data repository, validates it, and caches it on
the device. If the download fails, the app falls back to the cached copy
automatically. Nothing breaks in either case: questions keep whichever answer
they already had (your manual answer, a previously downloaded answer, or the
official placeholder).

### 1.3 Manage your manual answers

Tap **Your manual answers** in the Official answers section. The screen lists
every question of your selected test version that can carry a manual answer.
Each row shows the question and where its current effective answer comes from:

| Source label | Meaning |
| --- | --- |
| Your answer | Your saved manual override is in effect. |
| Downloaded | The downloaded snapshot resolves this question. |
| Official placeholder | Neither applies; the official placeholder text is in effect. |

Per row:

- **Edit (pencil)** opens the answer editor. If the question accepts exactly
  one official answer, the field is prefilled; if several are accepted, the
  field starts empty and the official list is shown read-only below (saving a
  joined string would match nothing). Save stores your text. Saving a value
  identical to the downloaded answer removes the override instead of storing
  it; an empty save is ignored. A failed save shows an alert.
- **Delete (trash, only on rows you overrode)** removes your override; the
  question goes back to the downloaded answer or the placeholder.

If a future download disagrees with one of your saved answers, the app asks:
**Update saved answer?** — *Keep mine* or *Overwrite with downloaded*.

### 1.4 Rules that never change

- Your manual answer is used **only while the question shows the official
  placeholder**. Questions with real bank answers are never overridden.
- Grading is untouched: resolved answers are compared with the same matching
  rules the official variants use.
- Jurisdiction-dependent resolution requires a configured jurisdiction;
  national "current officeholder" fields also require one. Without a
  jurisdiction, questions keep their placeholder text.

## Part 2 — Technical guide

### 2.1 The SwiftyCitizenNetworking package

`Packages/SwiftyCitizenNetworking` is a local Swift package (swift-tools 5.9,
iOS 17+) holding the download/cache/resolution layer:

| Type | Role |
| --- | --- |
| `OfficialAnswersTransport` | Protocol + default `URLSession` implementation (injectable for tests). |
| `OfficialAnswersService` | `@Observable` service: `current`, `refresh()`, `fetchOutcome`, cache. |
| `OfficialAnswersData` | Codable schema-v1 snapshot types (jurisdictions, national officials, `verifiedAt`, `sources`). |
| `OfficialAnswerResolver` | Pure resolution logic (see 2.3). |
| `OfficialAnswersFetchOutcome` | `neverFetched` / `fresh` / `cacheOnly` / `unavailable`. |

What deliberately stays in the app target: `ManualAnswerOverride` (SwiftData),
`ManualAnswerOverrideStore`, `ManualAnswerOverridePolicy`,
`OfficialAnswerEditSheet`, `OfficialAnswersSection`, `ManualOverridesView`,
`OverrideManagement`.

**Boundary rule:** package sources import only `Foundation`, `Observation`,
and `SwiftyCitizenCore` — never SwiftUI, SwiftData, or UIKit. The CI
`package` job (2.5) enforces it.

**Dependency note:** `Package.swift` depends on `../SwiftyCitizenCore` by
relative path, so the package is not portable to another repository on its
own; it moves with the monorepo.

Build the package locally (the same commands the CI job runs):

```sh
cd Packages/SwiftyCitizenCore
xcodebuild build -scheme 'SwiftyCitizenCore' -destination 'generic/platform=iOS Simulator'

cd ../SwiftyCitizenNetworking
xcodebuild build -scheme 'SwiftyCitizenNetworking' -destination 'generic/platform=iOS Simulator'
```

Do not use plain `swift build` as the independence check: the packages declare
`.iOS(.v17)` only, and the host (macOS) build defaults to a macOS 12 target
where the `Observation` macros are unavailable.

### 2.2 OfficialAnswersService API

```swift
@Observable public final class OfficialAnswersService {
    public private(set) var current: OfficialAnswersData?   // effective snapshot
    public private(set) var fetchOutcome: OfficialAnswersFetchOutcome
    public func refresh() async                              // fetch -> validate -> cache
    public var cacheURL: URL                                 // Application Support/official-answers.json
}
```

Fallback chain: remote fetch → validated cache → `nil` (UI keeps placeholder
text). The transport is constructor-injectable, so tests run without network.
`refresh()` sets `fetchOutcome`: `.fresh` on success, `.cacheOnly` when the
remote failed but a cache was served, `.unavailable` when both failed; it is
`.neverFetched` until the first `refresh()` completes.

### 2.3 OfficialAnswerResolver

| Member | Purpose |
| --- | --- |
| `fieldByStableID` | The 17 mapped stable IDs → `OfficialAnswerField`. |
| `overrideKey(stableID:testVersionRawValue:)` | `"<stableID>\|<rawVersion>"` override key. |
| `isPlaceholder(_:)` | True for the official placeholder wording. |
| `downloadedVariants(for:testVersion:jurisdictionCode:data:)` | Snapshot value for a question, or `nil`. |
| `apply(to:jurisdictionCode:data:overrides:)` | Builds effective `QuestionContent`s. |
| `canOverrideAnswer(_:)` | True only while a question shows a placeholder. |

Resolution precedence in `apply`: placeholder gate first (real answers are
never touched), then a stored override (trimmed, non-empty), then the
downloaded variant — which is jurisdiction-anchored (national fields also
require a configured jurisdiction) — and finally the original bank content.
Banks and `AnswerEvaluator` stay untouched.

### 2.4 Override storage and management

`ManualAnswerOverride` is a SwiftData model keyed uniquely by
(`stableID`, `testVersionRawValue`). `ManualAnswerOverrideStore` offers:

| Operation | Behavior |
| --- | --- |
| `upsert` | Stores/updates an override. |
| `saveEdit` | Like `upsert`, but when `downloadedText` matches the new value the override is removed instead of stored. |
| `snapshots(in:)` / `map(from:)` | `[String: String]` views for the resolver. |
| `delete(in:stableID:testVersion:)` | Removes the row (management screen trash button). |

`ManualAnswerOverridePolicy` (`needsPrompt` / `resolve` / `nextPresentable`)
drives the refresh-time conflict dialog (keep mine vs overwrite).

On the UI side, `OverrideManagement.rows(bank:data:jurisdictionCode:overrides:)`
is a pure model (sorted by stable ID, precedence mirroring the resolver) that
`ManualOverridesView` renders; editing reuses `OfficialAnswerEditSheet` with
the same save rule the in-session flows use.

### 2.5 CI: the package-independence job

`.github/workflows/swift.yml` defines a `package` job ("Package independence")
that builds both packages standalone — no Xcode project, no app target — via
the commands in 2.1. It runs on pushes to `main` and pull requests targeting
`main`, on the pinned `xcode-27` runner, inheriting the workflow-level
least-privilege `contents: read` permission. A regression that drags app code
into a package fails this job even when the full-app build passes.

### 2.6 Data pipeline

`data/official-answers.json` (repo root, deliberately outside the Xcode
synchronized groups) is the curated schema-v1 snapshot: 56 jurisdictions
(50 states + DC + PR/GU/AS/VI/MP) plus national officials, with `verifiedAt`
per block and recorded `sources`. The app fetches it at runtime from
raw.githubusercontent.com with a local cache. `scripts/update-official-answers.py`
plus the weekly `.github/workflows/update-official-answers.yml` refresh it from
public sources and open a review PR — they never auto-merge. Prefer fixing the
updater over hand-editing the JSON; any hand edit must carry a verified
`verifiedAt`.

### 2.7 Tests

| Suite | File(s) |
| --- | --- |
| Service + fetch outcome | `SwiftyCitizenTests/Domain/OfficialAnswersServiceTests.swift` |
| Snapshot data file | `SwiftyCitizenTests/Domain/OfficialAnswersDataFileTests.swift` |
| Resolver precedence | `SwiftyCitizenTests/Domain/OfficialAnswerResolverTests.swift` |
| Override store (incl. delete) | `SwiftyCitizenTests/Domain/ManualAnswerOverrideTests.swift` |
| Rows model | `SwiftyCitizenTests/Domain/OverrideManagementTests.swift` |
| UI (Settings section + management screen) | `SwiftyCitizenUITests/OfficialAnswersVisibilityUITests.swift` |

Run the unit suite and UI tests with the commands documented in `AGENTS.md`
(`xcodebuild test … -only-testing:SwiftyCitizenTests` for the gate; UI tests
are run manually on the simulator, not in CI).

## Related documents

- `docs/architecture/content-pipeline.md` — *Dynamic official answers* section.
- `docs/architecture/dependencies.md` — file-level dependency map.
- `docs/architecture/data-and-persistence.md` — SwiftData schema and policy.
- `odd/tasks/networking-package.md`, `odd/tasks/official-answers-visibility.md` — the ODD plans behind this work.
