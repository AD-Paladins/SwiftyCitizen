# SwiftyCitizen

An offline-first iOS study app for the USCIS naturalization civics test, built with SwiftUI and SwiftData.

SwiftyCitizen helps a learner study the official questions, practice answers aloud, and measure progress — without an account, a backend, or generative AI. It is a **study aid only**: it is not affiliated with, endorsed by, or connected to U.S. Citizenship and Immigration Services (USCIS) or any government agency, and the software is provided "as is" with no responsibility accepted for how it is used, misused, or distributed (the in-app Study aid notice carries the full text). It does not determine immigration eligibility, and it never presents generated content as an official USCIS question or answer.

## Features

- **Three selectable themes** (Civic Navy, Paper & Emerald, Study Calm) with semantic palette tokens and light/dark variants. Changing the theme in Settings re-renders the whole app live.
- **Flashcards** — reveal the official answer, self-assess (Again / Hard / Got it), advance.
- **Targeted review** — focus on due, unanswered, or weak questions computed from persisted attempt history; resume an interrupted session.
- **Mock test** — simulate the official civics test with the selected version's rules: fixed bank size, passing score, and early pass/fail. Answers are typed or dictated (voice answer input via `SFSpeechRecognizer`), evaluated deterministically.
- **Post-mock-test review window** — every faced question with the learner's response, the correct answer, and the question's bundled explanation (incorrect rows only).
- **Study aid notice** — configuration gate with the unofficial-statement, no-USCIS-affiliation, and no-liability clauses (en + es-419).
- **Progress dashboard** — today's review count, "Got it" rate, and remaining questions, computed from real data.
- **Local persistence** — configuration, sessions, and attempts are stored on-device via SwiftData; everything survives a relaunch without a network connection.

## Architecture

The app is organized in layers so that scoring, selection, and content logic stay testable without SwiftUI or SwiftData:

```text
content (bundled JSON)  →  pure domain (Foundation only)  →  persistence (SwiftData)  →  views (SwiftUI)
```

- **Pure files** (`AnswerEvaluator`, `FlashcardState`, `ReviewDeckBuilder`, `StudyProgressMetrics`, `ExamEngine`, `MockTestState`, `QuestionContent`, `StudyDomain`, ...) import only `Foundation`. They hold all business rules and can be unit-tested in isolation.
- **`@Model` files** (`SavedOnboardingConfiguration`, `StudySession`, `QuestionAttempt`) store learner state; they never contain business rules.
- **Views** drive pure state machines and hold no scoring or selection logic.

One-directional flow: content → pure domain → persistence → views. A pure type never imports a view or a `@Model`.

## Content and rules

Official question banks are bundled JSON, validated at load time:

| Bank | Version | Size | Source |
| --- | --- | --- | --- |
| `uscis-2008.json` | 2008 | 100 | Official 2008 civics test |
| `uscis-2025.json` | 2025 | 128 | Official 2025 civics test |
| `uscis-65-20.json` | 65/20 | 20 | *Derived* from the 2008 bank via a manifest |

The app distinguishes 2008, 2025, and 65/20 configurations and never mixes them. The filing-date rule selects the version; the 65/20 special consideration selects the designated subset. Scoring follows each version's official rules (e.g. 2025 asks 20 questions, 12 correct to pass).

## Getting started

Requirements: Xcode 27, iOS 27.0 target, simulator iPhone 17e.

```bash
# Build
xcodebuild build -project SwiftyCitizen.xcodeproj \
  -scheme SwiftyCitizen \
  -destination 'platform=iOS Simulator,id=11E7E98A-D558-4E53-B211-CB4ACD1FBB38'

# Test (385 tests across 37 suites)
xcodebuild test -project SwiftyCitizen.xcodeproj \
  -scheme SwiftyCitizen \
  -destination 'platform=iOS Simulator,id=44F7002B-4EA7-486B-980E-6CCCA354438D' \
  -parallel-testing-enabled NO \
  -only-testing:SwiftyCitizenTests
```

New `.swift` files under `SwiftyCitizen/` and `SwiftyCitizenTests/` are picked up automatically (`PBXFileSystemSynchronizedRootGroup`); do not edit `project.pbxproj` manually.

## Project layout

```text
SwiftyCitizen/            App shell, views, theme (pure domain lives in the core package)
SwiftyCitizen/Core/Content/QuestionBanks/   Bundled official question banks
Packages/SwiftyCitizenCore/       Pure domain package (parity with the Web core)
Packages/SwiftyCitizenNetworking/ Official-answers networking package
SwiftyCitizenTests/      Domain unit tests (385 tests across 37 suites)
docs/plan/               Product plan, design spec, screen inventory, USCIS rules
docs/architecture/       Implementation docs: flows, persistence, content, dependencies
odd/                     ODD feature documents and backlog
```

## Where to read next

- **Product direction** — `docs/plan/product-plan.md` (phases, scope), `docs/plan/screen-inventory.md` (screen responsibilities).
- **Authoritative rules** — `docs/plan/uscis-test-rules.md`.
- **How the code works** — `docs/architecture/README.md` (reading order), then `flow-flashcards.md`, `flow-mock-test.md`, `data-and-persistence.md`, `content-pipeline.md`, `dependencies.md`.
- **Current state and next slice** — `docs/plan/current-status.md`.

## Status

The content foundation, onboarding, dashboard, flashcards, targeted review, mock test with its post-test
review window, voice answer dictation, official-answers sync with manual overrides, the study aid notice,
settings, themes, the filing-date version advisor, and the accessibility pass are implemented and merged.
The design spec's remaining items (formal Dynamic Type / VoiceOver device review) are documented as
pending, together with es-419 translations for the newest keys (`odd/backlog.md`). Market-driven
candidates live in `odd/backlog.md` (F3 oral interview simulation, F4 languages, F5 answer-update
checks, F6 per-question SEO pages; F1 filing-date version advisor is done — see B5).

## License / note

SwiftyCitizen is a study aid. Official USCIS questions and answers remain the property of the U.S. government; this app does not make legal claims and never replaces official guidance.
