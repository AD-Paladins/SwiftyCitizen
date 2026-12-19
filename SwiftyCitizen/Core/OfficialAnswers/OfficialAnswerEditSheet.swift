import SwiftUI
import SwiftyCitizenCore

/// Edit affordance for a question's official answer (spec T3/S2): the learner types the answer
/// the app should use instead of the official placeholder. Saved as a `ManualAnswerOverride`
/// keyed by (stableID, testVersion). The prefill is the current effective answer text.
struct OfficialAnswerEditSheet: View {
    let question: QuestionContent
    let onSave: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(ThemeManager.self) private var themeManager
    @State private var text: String

    init(question: QuestionContent, onSave: @escaping (String) -> Void) {
        self.question = question
        self.onSave = onSave
        _text = State(initialValue: question.acceptedAnswerVariants.joined(separator: ", "))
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
