import SwiftUI
import SwiftyCitizenCore

/// F3 (odd/tasks/f3-oral-interview-ios.md, S1): voice-first oral interview
/// simulation — the officer voice reads each question, the learner answers by
/// dictation (typed fallback), and the existing graders score every answer.
///
/// The session state machine is the REUSED `MockTestState` (no parallel state
/// machine, parity with SwiftCitizen-Web odd/tasks/f3-oral-interview-web.md
/// L2): sequential question draw (`selectQuestions`), grading through the
/// existing `AnswerEvaluator`, the mock-test early pass/fail stops, and review
/// rows via `buildMockTestReviewRows` all stay single-sourced in the core.
/// The view only chains the existing voice components: `SpeechManager` (TTS)
/// reads each question aloud, `SpeechRecognitionManager` dictates the answer,
/// and the end-of-interview screen reuses `MockTestResultView`.
///
/// Scope notes (feature doc L3): the interview grades and reviews against the
/// STORED bank content — jurisdiction/override resolution stays a
/// mock-test-session concern; the interview keeps no StudySession persistence
/// (Web parity); the Home "Oral Simulator" card stays a placeholder — the
/// interview is entered from the Practice tab.
struct InterviewSessionView: View {
    let configuration: OnboardingConfiguration
    let bank: [QuestionContent]

    @Environment(ThemeManager.self) private var themeManager
    @Environment(SessionActivityCoordinator.self) private var sessionCoordinator
    private var palette: AppPalette { themeManager.palette }
    @Environment(\.dismiss) private var dismiss

    @State private var state: MockTestState
    @State private var answer = ""
    @State private var confirmsExit = false
    /// Owner review S3 (parity with web): the interview begins on an explicit
    /// Start instead of dropping into question 1 on appear.
    @State private var started = false
    /// Officer voice (TTS). QuestionCard's speaker control observes it too.
    @StateObject private var speech = SpeechManager()
    /// Dictation mic with the typed fallback (same manager/rules as the mock test).
    @StateObject private var dictation = SpeechRecognitionManager()

    init(configuration: OnboardingConfiguration) {
        self.configuration = configuration
        let version = configuration.selectedTestVersion
        self.bank = version.map { (try? QuestionBankLoader().load(version: $0)) ?? [] } ?? []
        // Same draw as the mock-test session: the configured maximum from the
        // bank, shuffled only when the learner enabled shuffleQuestions.
        let testConfiguration = configuration.testConfiguration
        _state = State(
            initialValue: MockTestState(
                questions: selectQuestions(
                    from: self.bank,
                    maximum: testConfiguration?.maximumQuestionsAsked ?? 0,
                    shuffleEnabled: configuration.shuffleQuestions),
                maximumQuestionsAsked: testConfiguration?.maximumQuestionsAsked ?? 0,
                passingScore: testConfiguration?.passingScore ?? 0
            ))
    }

    var body: some View {
        Group {
            if state.questions.isEmpty {
                ScrollView {
                    EmptyStateView(
                        systemImage: "exclamationmark.triangle",
                        title: "mocktestSessionContentUnavailable",
                        message:
                            "\(String(localized: "mocktestSessionContentUnavailableMessagePrefix"))\(configuration.selectedTestVersion?.displayName ?? "") \(String(localized: "mocktestSessionContentUnavailableMessageSuffixEmpty"))"
                    )
                    .padding(24)
                }
            } else if state.isComplete {
                completionView
            } else if !started {
                interviewSetupView
            } else {
                activeSessionView
            }
        }
        .navigationBarBackButtonHidden(true)
        .navigationTitle("oralSimTitle")
        .navigationBarTitleDisplayMode(.inline)
        .background(palette.canvas.ignoresSafeArea())
        // The officer voice reads each question as the interview advances (T2).
        .onChange(of: state.currentIndex) { _, _ in
            readCurrentQuestion()
        }
        // Tab-switch guard parity with the mock-test session.
        .onChange(of: sessionCoordinator.isActive) { _, active in
            if !active { endInterview() }
        }
        .onDisappear {
            // Never leave a dictation session or the officer voice running behind the view.
            dictation.stop()
            speech.stop()
            sessionCoordinator.setActive(false)
        }
        .confirmationDialog(
            "mocktestSessionEndTestConfirm",
            isPresented: $confirmsExit,
            titleVisibility: .visible
        ) {
            Button("mocktestSessionEndTest", role: .destructive) {
                endInterview()
            }
            Button("mocktestSessionKeepGoing", role: .cancel) {}
        }
    }

    // MARK: - Active session

    private var activeSessionView: some View {
        Group {
            ProgressView(value: progressFraction)
                .progressViewStyle(.linear)
                .tint(palette.primary)
                .accessibilityLabel("studyFlashcardHeaderProgress")

            SessionProgressHeader(
                progressText: state.progressText,
                onClose: { confirmsExit = true }
            )

            ScrollView {
                VStack(spacing: 16) {
                    if let question = state.currentQuestion {
                        // The officer voice reads the question: injecting the
                        // SpeechManager renders the speaker control on the card.
                        QuestionCard(question: question, speechManager: speech)
                    }

                    answerInput
                }
                .padding(20)
            }

            VStack(spacing: 0) {
                Divider()
                PrimaryActionButton(
                    title: "mocktestSessionRecordAnswer",
                    systemImage: "checkmark.circle.fill"
                ) {
                    submitAnswer()
                }
                .disabled(!isSubmitEnabled)
                .opacity(isSubmitEnabled ? 1 : 0.5)
            }
            .padding(20)
            .padding(.bottom, 8)
        }
    }

    /// Dictation mic + typed fallback: the final transcript appends to the field
    /// and the field stays editable (same contract as the mock-test session).
    @State private var stoppedFlash = false
    @State private var stoppedFlashTask: Task<Void, Never>?

    /// S3: announce each dictation transition and flash the stop cue briefly.
    private func cueChanged(isNowDictating: Bool) {
        AccessibilityNotification.Announcement(
            DictationCue.announcement(isActive: isNowDictating)
        ).post()
        stoppedFlashTask?.cancel()
        if isNowDictating {
            stoppedFlash = false
        } else {
            stoppedFlash = true
            stoppedFlashTask = Task { @MainActor in
                try? await Task.sleep(for: .seconds(2))
                if !Task.isCancelled { stoppedFlash = false }
            }
        }
    }

    private var answerInput: some View {
        VStack(alignment: .leading, spacing: 8) {
            // S3: dedicated dictation start/stop feedback (cue banner).
            DictationCueBanner(isActive: dictation.isDictating, showsStoppedFlash: stoppedFlash)
            if dictation.isAvailable {
                HStack {
                    // S1/D4: explicit per-session voice/text toggle.
                    InputModeToggleButton(mode: state.inputMode) { state.toggleInputMode() }
                    Spacer()
                    MicButton(isActive: dictation.isDictating) {
                        let expected = state.currentQuestion.map {
                            AnswerRecordingCap.expectedText(for: $0.acceptedAnswerVariants)
                        }
                        dictation.toggle(expectedAnswerText: expected)
                    }
                }
            }
            // S1/D4: the typed field hides while the session is in voice mode.
            if state.inputMode == .text {
                TextField("mocktestSessionTypeAnswer", text: $answer, axis: .vertical)
                    .textFieldStyle(.roundedBorder)
                    .lineLimit(3...6)
                    .padding(20)
                    .background(palette.surface, in: RoundedRectangle(cornerRadius: 12))
            }
            if !dictation.interimTranscript.isEmpty {
                Text(
                    String(localized: "voiceDictationListeningPrefix")
                        + dictation.interimTranscript
                )
                .font(.footnote)
                .foregroundStyle(palette.dimmed)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            if let notice = dictation.notice {
                Text(notice.message)
                    .font(.footnote)
                    .foregroundStyle(palette.warning)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .onChange(of: dictation.isDictating) { _, isNowDictating in
            cueChanged(isNowDictating: isNowDictating)
        }
    }

    // MARK: - Completion (early-stop banner + review)

    private var completionView: some View {
        VStack(spacing: 0) {
            // Early-stop banner (T2): shown only when the interview ended before
            // its last question because the pass/fail outcome was decided early.
            if Self.earlyStopReached(state: state) {
                earlyStopBanner
            }
            // Review at the end reuses the mock-test result screen (score, badge,
            // missed-question targeted review, question review rows, disclaimer).
            MockTestResultView(
                configuration: configuration,
                state: state,
                session: nil,
                missedQuestions: missedQuestions,
                userAnswers: userAnswers,
                reviewRows: reviewRows,
                onFinish: { dismiss() }
            )
        }
    }

    private var earlyStopBanner: some View {
        HStack(spacing: Space.sm.value) {
            Image(systemName: "flag.checkered")
                .foregroundStyle(palette.warning)
                .accessibilityHidden(true)
            Text("interviewEarlyStopBanner")
                .font(.footnote.weight(.medium))
                .foregroundStyle(palette.ink)
            Spacer()
        }
        .padding(12)
        .background(palette.warning.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
        .accessibilityElement(children: .combine)
    }

    // MARK: - Review data (mock-test review builder, stored variants)

    /// Review rows via the existing mock-test review builder. The interview uses
    /// the default resolver, so incorrect rows carry the STORED official variants
    /// (feature doc L3 scope note) and the unreached tail after an early stop is
    /// excluded.
    private var reviewRows: [MockTestReviewRow] {
        buildMockTestReviewRows(state: state)
    }

    private var missedQuestions: [QuestionContent] {
        let bankByID = Dictionary(uniqueKeysWithValues: bank.map { ($0.stableID, $0) })
        return state.answers
            .filter { !$0.isCorrect }
            .compactMap { bankByID[$0.questionStableID] }
    }

    private var userAnswers: [String: String] {
        state.answers
            .filter { !$0.isCorrect }
            .reduce(into: [String: String]()) { acc, answer in
                acc[answer.questionStableID] = answer.response
            }
    }

    // MARK: - Behavior

    /// Early-stop banner trigger (T2): the interview ended before its last
    /// question because the pass/fail outcome was decided early. Pure and
    /// static so the view wiring stays thin and the trigger is testable
    /// (SwiftyCitizenTests/Practice/InterviewSessionViewTests.swift).
    static func earlyStopReached(state: MockTestState) -> Bool {
        state.isComplete && state.currentIndex < state.maximumQuestionsAsked
    }

    private var progressFraction: Double {
        let total = state.maximumQuestionsAsked
        guard total > 0 else { return 0 }
        return Double(min(state.currentIndex + 1, total)) / Double(total)
    }

    private var isSubmitEnabled: Bool {
        state.currentQuestion != nil
            && !answer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func beginInterview() {
        started = true
        sessionCoordinator.setActive(true)
        // The final transcript appends to the answer; the field stays editable.
        dictation.onFinalTranscript = { text in
            answer = SpeechRecognitionManager.appendTranscript(
                current: answer, transcript: text)
        }
        readCurrentQuestion()
    }

    /// The officer voice reads the current question (T2); a completed interview
    /// never speaks a question the learner will not be asked.
    // MARK: - Setup screen (owner review S3)

    private var interviewSetupView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(String(localized: "interviewSetupTitle"))
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(palette.ink)
                Text(String(localized: "interviewSetupSummary"))
                    .font(.body)
                    .foregroundStyle(palette.ink)
                Button(String(localized: "interviewSetupStart")) {
                    beginInterview()
                }
                .buttonStyle(.borderedProminent)
                .tint(palette.primary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(24)
        }
    }

    private func readCurrentQuestion() {
        guard case .active = state.phase, let question = state.currentQuestion else { return }
        speech.speak(question.officialQuestion)
    }

    private func submitAnswer() {
        // The officer voice and any live dictation stop before the next question
        // (same teardown discipline as the mock-test session).
        speech.stop()
        dictation.stop()
        let response = answer.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !response.isEmpty else { return }
        // Grading flows through the reused MockTestState (existing graders); the
        // interview grades against the STORED bank content (feature doc L3).
        let phase = state.submit(response, answeredAt: .now)
        answer = ""
        // The officer voice for the next question is read by the
        // onChange(of: state.currentIndex) handler in body; reading it here as
        // well would speak the same question twice (judgment day #49 JD-P-001).
        guard case .active = phase else {
            sessionCoordinator.setActive(false)
            return
        }
    }

    /// The interview keeps no StudySession/QuestionAttempt persistence (feature
    /// doc L3, Web parity); leaving simply stops the voice and dismisses.
    private func endInterview() {
        speech.stop()
        dictation.stop()
        dismiss()
    }
}

#Preview {
    NavigationStack {
        InterviewSessionView(
            configuration: OnboardingConfiguration(
                filingDate: Date(),
                selectedTestVersion: .twoThousandTwentyFive,
                isSixtyFiveTwentyEligible: false,
                disclaimerAccepted: true,
                shuffleQuestions: false
            ))
    }
    .environment(ThemeManager())
    .environment(SessionActivityCoordinator())
}
