import SwiftData
import SwiftUI
import SwiftyCitizenCore
import SwiftyCitizenNetworking

/// Issue #64 (S1/S2/S5) — session-only expansion state for the question reader.
/// Pure value type so the toggle/reveal-all logic is unit-testable without a
/// simulator; nothing persists (reading is not progress).
struct QuestionReaderExpansion: Equatable {
    private(set) var expanded: Set<String>

    init(expanded: Set<String> = []) {
        self.expanded = expanded
    }

    func isExpanded(_ id: String) -> Bool {
        expanded.contains(id)
    }

    mutating func toggle(_ id: String) {
        if expanded.contains(id) {
            expanded.remove(id)
        } else {
            expanded.insert(id)
        }
    }

    mutating func revealAll(ids: [String]) {
        expanded = Set(ids)
    }

    mutating func hideAll() {
        expanded = []
    }
}

/// Traditional reader: every question of the bank with its official answer in
/// per-item show/hide (S1), grouped by topic, plus a global show/hide-all
/// control in the toolbar (S2). Entered from Settings — NOT the tab bar (S3).
/// Read-only v1: no scheduler, no Leitner, no persisted progress (S5).
struct QuestionReaderView: View {
    let configuration: OnboardingConfiguration

    @Environment(OfficialAnswersService.self) private var officialAnswers
    @Query private var answerOverrides: [ManualAnswerOverride]

    @State private var expansion = QuestionReaderExpansion()

    /// Stored manual overrides in the resolver's key format (same seam as flashcards,
    /// spec T2): the reader must show EFFECTIVE answers, not raw bank placeholders.
    private var overrideSnapshots: [String: String] {
        ManualAnswerOverrideStore.map(from: answerOverrides)
    }

    private var bank: [QuestionContent] {
        let version = configuration.selectedTestVersion ?? .twoThousandEight
        let raw = (try? QuestionBankLoader().load(version: version)) ?? []
        return OfficialAnswerResolver.apply(
            to: raw,
            jurisdictionCode: configuration.jurisdictionCode,
            data: officialAnswers.current,
            overrides: overrideSnapshots
        )
    }

    private var grouped: [(topic: String, rows: [QuestionContent])] {
        Dictionary(grouping: bank, by: { $0.topic })
            .sorted { $0.key < $1.key }
            .map { (topic: $0.key, rows: $0.value.sorted { $0.stableID < $1.stableID }) }
    }

    var body: some View {
        List {
            ForEach(grouped, id: \.topic) { group in
                Section(group.topic) {
                    ForEach(group.rows, id: \.stableID) { question in
                        DisclosureGroup(
                            isExpanded: binding(for: question.stableID)
                        ) {
                            answerBlock(question)
                        } label: {
                            Text(question.officialQuestion)
                                .font(CivicText.bodyMD.font)
                        }
                    }
                }
            }
        }
        .navigationTitle(Text("questionReaderTitle"))
        .toolbar {
            Button(action: toggleAll) {
                Image(systemName: expansion.expanded.isEmpty ? "eye" : "eye.slash")
            }
            .accessibilityLabel(
                Text(expansion.expanded.isEmpty ? "questionReaderShowAll" : "questionReaderHideAll")
            )
        }
    }

    @ViewBuilder
    private func answerBlock(_ question: QuestionContent) -> some View {
        VStack(alignment: .leading, spacing: Space.sm.value) {
            if let primary = question.acceptedAnswerVariants.first {
                Text(primary)
                    .font(CivicText.bodyMD.font)
                    .foregroundStyle(.primary)
            }
            ForEach(question.acceptedAnswerVariants.dropFirst(), id: \.self) { variant in
                Text(variant)
                    .font(CivicText.bodySM.font)
                    .foregroundStyle(.secondary)
            }
            if let explanation = question.explanation, !explanation.isEmpty {
                Text(explanation)
                    .font(CivicText.bodySM.font)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, Space.xs.value)
    }

    private func binding(for id: String) -> Binding<Bool> {
        Binding(
            get: { expansion.isExpanded(id) },
            set: { _ in expansion.toggle(id) }
        )
    }

    private func toggleAll() {
        let ids = bank.map(\.stableID)
        if expansion.expanded.count == ids.count, !ids.isEmpty {
            expansion.hideAll()
        } else {
            expansion.revealAll(ids: ids)
        }
    }
}