//
//  ContentView.swift
//  SwiftyCitizen
//
//  Created by andres paladines on 9/10/26.
//

import SwiftData
import SwiftUI
import SwiftyCitizenCore
import SwiftyCitizenNetworking

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(OfficialAnswersService.self) private var officialAnswers
    @Query private var savedConfigurations: [SavedOnboardingConfiguration]
    @Query private var answerOverrides: [ManualAnswerOverride]
    @State private var dismissedConflictIDs: Set<String> = []

#if DEBUG
    /// UI-verification hook (PENDING.md §4): on a fresh simulator there is no saved
    /// configuration, so `-uiOpenReader` supplies a default 2008 configuration that lets the
    /// shell — and the HomeDashboardView reader hook — render headless.
    private static let debugFallbackConfiguration: OnboardingConfiguration? = {
        guard CommandLine.arguments.contains("-uiOpenReader") else { return nil }
        return OnboardingConfiguration(
            filingDate: nil,
            selectedTestVersion: .twoThousandEight,
            isSixtyFiveTwentyEligible: false,
            disclaimerAccepted: true,
            shuffleQuestions: false
        )
    }()
#else
    private static let debugFallbackConfiguration: OnboardingConfiguration? = nil
#endif

    var body: some View {
        Group {
            if let configuration = savedConfigurations.first?.configuration ?? Self.debugFallbackConfiguration {
                MainTabView(configuration: configuration)
            } else {
                NavigationStack {
                    WelcomeView()
                }
            }
        }
        // Dynamic official answers (spec T1/S6): refresh the downloaded snapshot on launch.
        // The fallback chain (remote → cache → nil) lives in the service; a nil result just
        // leaves the official bank placeholder text in place.
        .task {
            await officialAnswers.refresh()
        }
        // When new data differs from a stored manual override, offer overwrite-vs-keep (S6).
        // Presentation is derived from state, not change detection, so a conflict already
        // present at first render also presents, and resolving one surfaces the next, if any
        // (JD-A-003/B-002). Cancel defers the conflict until the next launch.
        .confirmationDialog(
            "officialAnswersConflictTitle",
            isPresented: Binding(
                get: { presentableConflict != nil },
                set: { isPresented in
                    if !isPresented, let conflict = presentableConflict {
                        dismissedConflictIDs.insert(conflict.id)
                    }
                }
            ),
            titleVisibility: .visible
        ) {
            Button("officialAnswersConflictKeepMine") {
                resolvePendingConflict(.keepMine)
            }
            Button("officialAnswersConflictOverwrite") {
                resolvePendingConflict(.overwrite)
            }
            Button("officialAnswersCancel", role: .cancel) {}
        } message: {
            if let conflict = presentableConflict {
                Text(
                    String(
                        format: String(localized: "officialAnswersConflictMessage"),
                        conflict.questionText,
                        conflict.row.answerText,
                        conflict.downloadedText))
            }
        }
    }

    /// A stored manual override whose value differs from the freshly downloaded answer and has
    /// not already been acknowledged by the learner (spec S6).
    private struct OverrideConflict: Identifiable {
        let row: ManualAnswerOverride
        let downloadedText: String
        /// The official question text (JD-A-002/B-001); falls back to the stableID when the
        /// bank cannot be loaded.
        let questionText: String
        var promptID: String { row.questionStableID }
        var id: String {
            OfficialAnswerResolver.overrideKey(
                stableID: row.questionStableID,
                testVersionRawValue: row.testVersionRawValue
            )
        }
    }

    private var pendingConflicts: [OverrideConflict] {
        let data = officialAnswers.current
        let jurisdictionCode = savedConfigurations.first?.jurisdictionCode
        var conflicts: [OverrideConflict] = []
        for row in answerOverrides {
            guard let version = USCISTestVersion(rawValue: row.testVersionRawValue),
                let variants = OfficialAnswerResolver.downloadedVariants(
                    for: row.questionStableID,
                    testVersion: version,
                    jurisdictionCode: jurisdictionCode,
                    data: data
                )
            else { continue }
            let downloadedText = variants.joined(separator: ", ")
            if ManualAnswerOverridePolicy.needsPrompt(
                overrideText: row.answerText,
                keptDownloadedText: row.keptDownloadedText,
                downloadedText: downloadedText
            ) {
                conflicts.append(
                    OverrideConflict(
                        row: row,
                        downloadedText: downloadedText,
                        questionText: QuestionBankLoader.officialQuestionText(
                            for: row.questionStableID,
                            version: version
                        ) ?? row.questionStableID
                    ))
            }
        }
        // Deterministic surfacing order (JD-A-006): sorted by conflict id so the sequence
        // does not depend on the unordered @Query fetch.
        return conflicts.sorted { $0.id < $1.id }
    }

    /// The pending conflict the UI may present: excludes ones the learner cancelled this
    /// session so a cancelled prompt stays dismissed until the next launch (JD-A-003/B-002);
    /// the rule lives in `OfficialAnswersConflictDeferral` and is tested in isolation
    /// (JD-A-006).
    private var presentableConflict: OverrideConflict? {
        guard
            let id = OfficialAnswersConflictDeferral.nextPresentable(
                pendingIDs: pendingConflicts.map(\.id),
                dismissedIDs: dismissedConflictIDs
            )
        else { return nil }
        return pendingConflicts.first { $0.id == id }
    }

    private func resolvePendingConflict(_ choice: ManualAnswerOverridePolicy.Choice) {
        guard let conflict = presentableConflict else { return }
        let resolved = ManualAnswerOverridePolicy.resolve(
            overrideText: conflict.row.answerText,
            keptDownloadedText: conflict.row.keptDownloadedText,
            downloadedText: conflict.downloadedText,
            choice: choice
        )
        conflict.row.answerText = resolved.answerText
        conflict.row.keptDownloadedText = resolved.keptDownloadedText
        try? modelContext.save()
    }
}

#Preview {
    ContentView()
        .environment(ThemeManager())
        .environment(OfficialAnswersService())
        .modelContainer(
            for: [SavedOnboardingConfiguration.self, ManualAnswerOverride.self], inMemory: true)
}

private struct WelcomeView: View {
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(ThemeManager.self) private var themeManager
    private var palette: AppPalette { themeManager.palette }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Spacer(minLength: 0)

                Image(systemName: "building.columns.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(.tint)
                    .accessibilityHidden(true)

                Text("welcomeTitle")
                    .font(.largeTitle.bold())

                Text("welcomeSubtitle")
                    .font(.title3)

                Text("welcomeDisclaimer")
                    .foregroundStyle(palette.dimmed)

                Spacer(minLength: 0)

                NavigationLink("welcomeSetUpButton", destination: TestConfigurationView())
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .frame(maxWidth: .infinity)
            }
            .frame(maxWidth: .infinity, minHeight: verticalSizeClass == .compact ? 400 : 600)
            .padding(24)
        }
        .defaultScrollAnchor(.center)
        .navigationTitle("welcomeNavTitle")
        .background(palette.canvas.ignoresSafeArea())
    }
}
