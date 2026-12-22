import SwiftData
import SwiftUI
import SwiftyCitizenCore
import SwiftyCitizenNetworking

/// Management screen for manual official-answer overrides (official-answers-visibility, S5):
/// lists the questions of the configured test version that the resolver can override, shows
/// the source of the current effective answer (your override / downloaded / official
/// placeholder), and offers edit (reusing `OfficialAnswerEditSheet`) and delete. Rules are
/// unchanged: an override wins only while the question shows a placeholder, and a real bank
/// answer is never overridden.
struct ManualOverridesView: View {
    let configuration: OnboardingConfiguration

    @Environment(\.modelContext) private var modelContext
    @Environment(OfficialAnswersService.self) private var officialAnswers
    @Environment(ThemeManager.self) private var themeManager
    @Query private var overrideRows: [ManualAnswerOverride]
    @State private var editingQuestion: QuestionContent?
    @State private var saveFailed = false

    private var palette: AppPalette { themeManager.palette }

    private var bank: [QuestionContent] {
        guard let version = configuration.selectedTestVersion else { return [] }
        return (try? QuestionBankLoader().load(version: version)) ?? []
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
        .sheet(item: $editingQuestion) { question in
            OfficialAnswerEditSheet(question: question) { text in
                saveOverride(for: question, text: text)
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
                    editingQuestion = bank.first { $0.stableID == row.stableID }
                } label: {
                    Image(systemName: "pencil")
                        .accessibilityLabel("officialAnswersEditAction")
                }
                .buttonStyle(.bordered)
                if row.hasOverride {
                    Button {
                        deleteOverride(stableID: row.stableID)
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

    private func deleteOverride(stableID: String) {
        guard let version = configuration.selectedTestVersion else { return }
        do {
            try ManualAnswerOverrideStore.delete(
                in: modelContext,
                stableID: stableID,
                testVersion: version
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
