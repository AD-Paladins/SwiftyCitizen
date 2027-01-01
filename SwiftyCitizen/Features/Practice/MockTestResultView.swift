import SwiftData
import SwiftUI
import SwiftyCitizenCore

struct MockTestResultView: View {
    let configuration: OnboardingConfiguration
    let state: MockTestState
    let session: StudySession?
    let missedQuestions: [QuestionContent]
    let userAnswers: [String: String]
    /// Every faced question (answered or skipped) in deck order, built by
    /// `buildMockTestReviewRows` in `MockTestSessionView`. Unreached tail excluded (S2).
    let reviewRows: [MockTestReviewRow]
    let onFinish: () -> Void

    @Environment(ThemeManager.self) private var themeManager
    private var palette: AppPalette { themeManager.palette }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                outcomeBadge

                VStack(spacing: 8) {
                    Text(
                        "\(state.correctCount) \(String(localized: "commonOf")) \(state.maximumQuestionsAsked) \(String(localized: "mocktestResultCorrectAdjective"))"
                    )
                    .font(.title.bold())
                    .foregroundStyle(palette.ink)
                    Text(
                        "\(String(localized: "mocktestResultPassingScoreLabel"))\(state.passingScore)"
                    )
                    .font(.subheadline)
                    .foregroundStyle(palette.dimmed)
                }

                if !missedQuestions.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("mocktestResultReviewMissed")
                            .font(.headline)
                            .foregroundStyle(palette.ink)
                        let unit =
                            missedQuestions.count == 1
                            ? String(localized: "mocktestResultIncorrectSingular")
                            : String(localized: "mocktestResultIncorrectPlural")
                        Text("\(missedQuestions.count) \(unit)")
                            .font(.footnote)
                            .foregroundStyle(palette.dimmed)

                        NavigationLink {
                            FlashcardSessionView(
                                configuration: configuration,
                                mode: .targetedReview,
                                questions: missedQuestions,
                                userAnswers: userAnswers
                            )
                        } label: {
                            Label("mocktestResultReviewInTargeted", systemImage: "target")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        .tint(palette.primary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                if !skippedQuestions.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("mocktestResultSkippedDuringTest")
                            .font(.headline)
                            .foregroundStyle(palette.ink)
                        let unit =
                            skippedQuestions.count == 1
                            ? String(localized: "mocktestResultDeferredSingular")
                            : String(localized: "mocktestResultDeferredPlural")
                        Text(
                            "\(String(localized: "mocktestResultDeferredPrefix"))\(skippedQuestions.count) \(unit)"
                        )
                        .font(.footnote)
                        .foregroundStyle(palette.dimmed)

                        NavigationLink {
                            FlashcardSessionView(
                                configuration: configuration,
                                mode: .targetedReview,
                                questions: skippedQuestions,
                                userAnswers: userAnswers
                            )
                        } label: {
                            Label("mocktestResultReviewSkipped", systemImage: "target")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        .tint(palette.primary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                if !reviewRows.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("mocktestResultQuestionReview")
                            .font(.headline)
                            .foregroundStyle(palette.ink)

                        ForEach(reviewRows) { row in
                            MockTestReviewRowCard(row: row)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                Text("mocktestResultDisclaimer")
                    .font(.footnote)
                    .foregroundStyle(palette.dimmed)
                    .multilineTextAlignment(.center)

                PrimaryActionButton(title: "mocktestResultDone", systemImage: "checkmark") {
                    onFinish()
                }
            }
            .padding(20)
        }
        .background(palette.canvas.ignoresSafeArea())
    }

    private var skippedQuestions: [QuestionContent] {
        guard let version = configuration.selectedTestVersion else { return [] }
        let bank = (try? QuestionBankLoader().load(version: version)) ?? []
        let bankByID = Dictionary(uniqueKeysWithValues: bank.map { ($0.stableID, $0) })
        // Skips are read from the persisted session so they survive relaunch, not in-memory state.
        return (session?.skippedStableIDs ?? []).compactMap { bankByID[$0] }
    }

    @ViewBuilder
    private var outcomeBadge: some View {
        switch state.phase {
        case .complete(let outcome) where outcome == .passed:
            Label("mocktestResultPassed", systemImage: "checkmark.seal.fill")
                .font(.headline)
                .foregroundStyle(palette.success)
        case .complete(let outcome) where outcome == .failed:
            Label("mocktestResultNotPassed", systemImage: "xmark.circle.fill")
                .font(.headline)
                .foregroundStyle(palette.danger)
        default:
            Text("—")
        }
    }
}

/// One row of the post-mock-test question review (odd/tasks/mock-test-review-window-ios.md).
///
/// Lightweight by design (J2): no AnswerCard, no SpeechManager, no explanation — the row reuses
/// AnswerCard's visual language instead: verdict seal for correct, comparison block (your answer
/// vs official variants) for incorrect, SessionFeedbackIndicator-style mark. Marks render as
/// text labels, never color alone (S5). The verdict comes from the recorded answer (J3); the
/// selection-mode response displays verbatim (J5).
struct MockTestReviewRowCard: View {
    let row: MockTestReviewRow

    @Environment(ThemeManager.self) private var themeManager
    private var palette: AppPalette { themeManager.palette }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(row.questionText)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(palette.ink)
                .frame(maxWidth: .infinity, alignment: .leading)

            mark

            if case .correct = row.outcome {
                // Owner review S1 (parity with web, «es mejor mostrar todo»): correct
                // rows show the learner's response and the official answers too.
                comparisonBlock
            } else if case .incorrect = row.outcome {
                comparisonBlock
                explanationBlock
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .cardStyle()
        .accessibilityElement(children: .combine)
    }

    /// SessionFeedbackIndicator-style mark: icon (hidden from VoiceOver) + text label, so the
    /// verdict is conveyed as text, not color alone (S5).
    private var mark: some View {
        let feedback = Self.feedback(for: row.outcome, palette: palette)
        return HStack(alignment: .center, spacing: Space.sm.value) {
            Image(systemName: feedback.image)
                .font(.headline)
                .foregroundStyle(feedback.tint)
                .accessibilityHidden(true)
            Text(feedback.label)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(palette.ink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(feedback.tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
    }

    private static func feedback(
        for outcome: MockTestReviewOutcome,
        palette: AppPalette
    ) -> (image: String, label: String, tint: Color) {
        switch outcome {
        case .correct:
            return (
                "checkmark.seal.fill", String(localized: "mocktestResultCorrectLabel"),
                palette.success
            )
        case .incorrect:
            return (
                "xmark.circle.fill", String(localized: "mocktestResultIncorrectLabel"),
                palette.danger
            )
        case .skipped:
            return (
                "arrow.counterclockwise", String(localized: "mocktestResultSkippedLabel"),
                palette.warning
            )
        }
    }

    /// AnswerCard.comparisonColumn pattern: learner response vs official variants, side by side.
    /// Skipped rows never reach here (no user response, no correct answer — S2/S3).
    private var comparisonBlock: some View {
        HStack(alignment: .top, spacing: 12) {
            answerBlock(
                title: String(localized: "studyFlashcardYourAnswer"),
                text: row.userResponse ?? "",
                systemImage:
                    row.outcome == .correct ? "checkmark.circle.fill" : "xmark.circle.fill",
                color: row.outcome == .correct ? palette.success : palette.danger
            )
            .frame(maxWidth: .infinity, alignment: .leading)

            officialVariantsBlock
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var officialVariantsBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "checkmark.seal.fill")
                    .font(CivicText.labelSM.font)
                    .foregroundStyle(palette.primary)
                    .accessibilityHidden(true)
                Text("studyFlashcardOfficialAnswer")
                    .font(CivicText.labelSM.font.weight(.semibold))
                    .foregroundStyle(palette.ink)
            }

            ForEach(row.correctAnswer ?? [], id: \.self) { variant in
                HStack(alignment: .top, spacing: 8) {
                    if (row.correctAnswer?.count ?? 0) > 1 {
                        Image(systemName: "checkmark")
                            .font(.footnote.bold())
                            .foregroundStyle(palette.success)
                            .accessibilityHidden(true)
                    }
                    Text(variant)
                        .font(.body.weight(.medium))
                        .foregroundStyle(palette.ink)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    /// F2 (odd/tasks/mock-review-explanations-ios.md, S2): the question's bank-attached
    /// explanation under the official variants, on incorrect rows only; plain text,
    /// never color alone; hidden entirely when the question carries none.
    private var explanationBlock: some View {
        let hasExplanation = row.explanation?.isEmpty == false
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Image(systemName: "book.closed")
                    .font(CivicText.labelSM.font)
                    .foregroundStyle(palette.dimmed)
                    .accessibilityHidden(true)
                Text(String(localized: "mocktestReviewWhy"))
                    .font(CivicText.labelSM.font.weight(.semibold))
                    .foregroundStyle(palette.dimmed)
            }
            Text(row.explanation ?? "")
                .font(.footnote)
                .foregroundStyle(palette.ink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .opacity(hasExplanation ? 1 : 0)
        .accessibilityHidden(!hasExplanation)
    }

    private func answerBlock(title: String, text: String, systemImage: String, color: Color)
        -> some View
    {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Image(systemName: systemImage)
                    .font(.footnote.bold())
                    .foregroundStyle(color)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(palette.dimmed)
            }
            Text(text)
                .font(.footnote)
                .foregroundStyle(palette.ink)
        }
    }
}

#Preview {
    NavigationStack {
        MockTestResultView(
            configuration: OnboardingConfiguration(
                filingDate: Date(),
                selectedTestVersion: .twoThousandTwentyFive,
                isSixtyFiveTwentyEligible: false,
                disclaimerAccepted: true,
                shuffleQuestions: false
            ),
            state: .init(
                questions: [],
                maximumQuestionsAsked: 10,
                passingScore: 6
            ),
            session: nil,
            missedQuestions: [],
            userAnswers: [:],
            reviewRows: [
                MockTestReviewRow(
                    stableID: "1",
                    questionText: "What is the supreme law of the land?",
                    outcome: .correct,
                    userResponse: "the Constitution",
                    correctAnswer: nil
                ),
                MockTestReviewRow(
                    stableID: "2",
                    questionText: "Who is the president of the United States?",
                    outcome: .incorrect,
                    userResponse: "wrong answer",
                    correctAnswer: ["Donald Trump"]
                ),
                MockTestReviewRow(
                    stableID: "3",
                    questionText: "What year did World War II end?",
                    outcome: .skipped,
                    userResponse: nil,
                    correctAnswer: nil
                ),
            ],
            onFinish: {}
        )
    }
    .environment(ThemeManager())
    .modelContainer(
        for: [SavedOnboardingConfiguration.self, StudySession.self, QuestionAttempt.self],
        inMemory: true)
}
