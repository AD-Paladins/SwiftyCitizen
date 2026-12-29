import SwiftData
import SwiftUI
import SwiftyCitizenCore
import SwiftyCitizenNetworking

/// Management screen for manual official-answer overrides (official-answers-visibility, S5):
/// lists every mapped question of the two published banks — the 17 questions the resolver can
/// override, regardless of the configured test version (2026-12-29 user decision; the per-version
/// filter hid rows whenever the configured bank mapped fewer IDs), shows the source of the
/// current effective answer (your override / downloaded / official placeholder), and offers edit
/// (reusing `OfficialAnswerEditSheet`) and delete. Rules are unchanged: an override wins only
/// while the question shows a placeholder, and a real bank answer is never overridden. Each
/// row's override is keyed by the question's own test version.
struct ManualOverridesView: View {
    let configuration: OnboardingConfiguration

    @Environment(\.modelContext) private var modelContext
    @Environment(OfficialAnswersService.self) private var officialAnswers
    @Environment(ThemeManager.self) private var themeManager
    @Query private var overrideRows: [ManualAnswerOverride]
    @State private var editingTarget: EditingTarget?
    @State private var saveFailed = false

    /// The question being edited plus its field prefill; Identifiable so `.sheet(item:)`
    /// can present it.
    private struct EditingTarget: Identifiable {
        let question: QuestionContent
        let prefill: String
        var id: String { question.stableID }
    }

    private var palette: AppPalette { themeManager.palette }

    /// The two published banks only. The 65/20 bank is derived from 2008 and reuses its
    /// stableIDs, so including it would duplicate rows for the same mapped IDs.
    static func manageableBanks() throws -> [QuestionContent] {
        let loader = QuestionBankLoader()
        return try loader.load(version: .twoThousandEight)
            + loader.load(version: .twoThousandTwentyFive)
    }

    private var bank: [QuestionContent] {
        (try? Self.manageableBanks()) ?? []
    }

    /// Prefill for the edit sheet: the learner's stored override is the only safe prefill.
    /// The downloaded effectiveText joins several variants with ", " (unmatchable as one
    /// override, JD-A-005/B-003) and the placeholder text is bank content, not an answer.
    static func editPrefill(
        source: OverrideManagement.Source,
        effectiveText: String,
        acceptedVariantCount: Int
    ) -> String {
        guard acceptedVariantCount == 1 else { return "" }
        switch source {
        case .override:
            return effectiveText
        case .downloaded, .placeholder:
            return ""
        }
    }

    private var rows: [OverrideManagement.Row] {
        OverrideManagement.rows(
            bank: bank,
            data: officialAnswers.current,
            jurisdictionCode: configuration.jurisdictionCode,
            overrides: ManualAnswerOverrideStore.map(from: overrideRows)
        )
    }

    var body: some View {
        List {
            if rows.isEmpty {
                ContentUnavailableView(
                    "officialAnswersOverridesEmpty",
                    systemImage: "checkmark.seal"
                )
            } else {
                Section {
                    ForEach(rows) { row in
                        rowView(row)
                    }
                } header: {
                    Text("officialAnswersOverridesIntro")
                        .font(CivicText.bodySM.font)
                        .foregroundStyle(palette.dimmed)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(palette.canvas.ignoresSafeArea())
        .navigationTitle("officialAnswersOverridesTitle")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $editingTarget) { target in
            OfficialAnswerEditSheet(question: target.question, prefill: target.prefill) { text in
                saveOverride(for: target.question, text: text)
            }
        }
        .alert(
            String(localized: "officialAnswersSaveFailed"),
            isPresented: $saveFailed
        ) {
            Button(String(localized: "officialAnswersSaveFailedOk"), role: .cancel) {}
        }
    }

    private func rowView(_ row: OverrideManagement.Row) -> some View {
        HStack(alignment: .top, spacing: Space.md.value) {
            VStack(alignment: .leading, spacing: Space.xs.value) {
                Text(row.questionText)
                    .font(CivicText.bodyMD.font)
                    .foregroundStyle(palette.ink)
                HStack(spacing: Space.sm.value) {
                    Text(sourceLabel(row.source))
                        .font(CivicText.labelSM.font)
                        .foregroundStyle(sourceColor(row.source))
                    Text(verbatim: row.effectiveText)
                        .font(CivicText.bodySM.font)
                        .foregroundStyle(palette.dimmed)
                        .lineLimit(2)
                }
            }
            Spacer(minLength: Space.sm.value)
            VStack(spacing: Space.md.value) {
                Button {
                    guard let question = bank.first(where: { $0.stableID == row.stableID }) else { return }
                    editingTarget = EditingTarget(
                        question: question,
                        prefill: Self.editPrefill(
                            source: row.source,
                            effectiveText: row.effectiveText,
                            acceptedVariantCount: question.acceptedAnswerVariants.count
                        )
                    )
                } label: {
                    Image(systemName: "pencil")
                        .accessibilityLabel("officialAnswersEditAction")
                }
                .buttonStyle(.bordered)
                if row.hasOverride {
                    Button {
                        if let question = bank.first(where: { $0.stableID == row.stableID }) {
                            deleteOverride(for: question)
                        }
                    } label: {
                        Image(systemName: "trash")
                            .foregroundStyle(palette.danger)
                            .accessibilityLabel("officialAnswersDeleteAction")
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
        .padding(.vertical, Space.xs.value)
    }

    /// Mirrors the in-session save rule (FlashcardSessionView): trim, ignore empty, pass the
    /// downloaded value so an edit matching it removes the override instead of storing it.
    private func saveOverride(for question: QuestionContent, text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let downloaded = OfficialAnswerResolver.downloadedVariants(
            for: question.stableID,
            testVersion: question.testVersion,
            jurisdictionCode: configuration.jurisdictionCode,
            data: officialAnswers.current
        )?.joined(separator: ", ")
        do {
            try ManualAnswerOverrideStore.saveEdit(
                in: modelContext,
                stableID: question.stableID,
                testVersion: question.testVersion,
                answerText: trimmed,
                downloadedText: downloaded
            )
            try modelContext.save()
        } catch {
            saveFailed = true
        }
    }

    /// Deletes by the question's own test version: with the cross-bank list a row may belong
    /// to the other published bank than the configured one.
    private func deleteOverride(for question: QuestionContent) {
        do {
            try ManualAnswerOverrideStore.delete(
                in: modelContext,
                stableID: question.stableID,
                testVersion: question.testVersion
            )
            try modelContext.save()
        } catch {
            saveFailed = true
        }
    }

    private func sourceLabel(_ source: OverrideManagement.Source) -> LocalizedStringKey {
        switch source {
        case .override: "officialAnswersSourceOverride"
        case .downloaded: "officialAnswersSourceDownloaded"
        case .placeholder: "officialAnswersSourcePlaceholder"
        }
    }

    private func sourceColor(_ source: OverrideManagement.Source) -> Color {
        switch source {
        case .override: palette.primary
        case .downloaded: palette.success
        case .placeholder: palette.dimmed
        }
    }
}
