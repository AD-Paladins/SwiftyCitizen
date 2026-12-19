import SwiftUI
import SwiftyCitizenCore

/// Edit affordance for a question's official answer (spec T3/S2): the learner types the answer
/// the app should use instead of the official placeholder. Saved as a `ManualAnswerOverride`
/// keyed by (stableID, testVersion). The prefill is the single effective variant, or empty when
/// several are accepted so an unedited save cannot collapse them into one unmatchable string
/// (JD-A-005/B-003); the full accepted list then renders read-only.
struct OfficialAnswerEditSheet: View {
    let question: QuestionContent
    let onSave: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(ThemeManager.self) private var themeManager
    @State private var text: String

    init(question: QuestionContent, onSave: @escaping (String) -> Void) {
        self.question = question
        self.onSave = onSave
        _text = State(initialValue: Self.initialPrefill(for: question.acceptedAnswerVariants))
    }

    /// Prefill rule (JD-A-005/B-003): a single accepted variant prefills the field so an
    /// unedited save preserves grading; several variants joined with ", " would match nothing,
    /// so the field starts empty and the official list renders read-only.
    static func initialPrefill(for variants: [String]) -> String {
        variants.count == 1 ? variants[0] : ""
    }

    private var trimmedText: String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.md.value) {
            Text("officialAnswersEditTitle")
                .font(CivicText.headlineMD.font)
                .foregroundStyle(palette.ink)

            Text(question.officialQuestion)
                .font(CivicText.bodySM.font)
                .foregroundStyle(palette.dimmed)
                .multilineTextAlignment(.leading)

            Text("officialAnswersEditPrompt")
                .font(CivicText.bodySM.font)
                .foregroundStyle(palette.dimmed)
                .multilineTextAlignment(.leading)

            if question.acceptedAnswerVariants.count > 1 {
                Text("officialAnswersEditVariantsNote")
                    .font(CivicText.bodySM.font)
                    .foregroundStyle(palette.dimmed)
                ForEach(question.acceptedAnswerVariants, id: \.self) { variant in
                    Text(variant)
                        .font(CivicText.bodySM.font.weight(.medium))
                        .foregroundStyle(palette.ink)
                }
            }

            TextField("officialAnswersEditPlaceholder", text: $text, axis: .vertical)
                .lineLimit(1...4)
                .padding(12)
                .background(palette.canvas, in: RoundedRectangle(cornerRadius: 12))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(palette.dimmed.opacity(0.3), lineWidth: 1)
                )

            HStack(spacing: Space.sm.value) {
                Button("officialAnswersCancel", role: .cancel) {
                    dismiss()
                }
                .frame(maxWidth: .infinity)

                Button {
                    onSave(trimmedText)
                    dismiss()
                } label: {
                    Text("officialAnswersSave")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(trimmedText.isEmpty)
            }
        }
        .padding(Space.lg.value)
        .presentationDetents([.medium])
    }

    private var palette: AppPalette { themeManager.palette }
}
