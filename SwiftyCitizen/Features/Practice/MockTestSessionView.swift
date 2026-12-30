import SwiftData
import SwiftUI
import SwiftyCitizenCore
import SwiftyCitizenNetworking

struct MockTestSessionView: View {
    /// S4/D3: opt-in yolo session flow; default off keeps the continue-button flow.
    @AppStorage("yoloSessionModeEnabled") private var yoloEnabled = false
    let configuration: OnboardingConfiguration
    let version: USCISTestVersion
    let bank: [QuestionContent]

    @Environment(ThemeManager.self) private var themeManager
    @Environment(SessionActivityCoordinator.self) private var sessionCoordinator
    @Environment(OfficialAnswersService.self) private var officialAnswers
    private var palette: AppPalette { themeManager.palette }
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query private var answerOverrides: [ManualAnswerOverride]

    @State private var state: MockTestState
    @State private var answer = ""
    @State private var selectedOptionIndexes: [Int] = []
    @State private var session: StudySession?
    @State private var confirmsExit = false
    @State private var review: MockTestAnswer?
    @State private var showOfficialAnswer = false
    @State private var editingQuestion: QuestionContent? = nil
    /// Voice answer dictation (odd/tasks/voice-answer-recognition-ios.md T1).
    @StateObject private var dictation = SpeechRecognitionManager()

    init(configuration: OnboardingConfiguration, version: USCISTestVersion) {
        self.configuration = configuration
        self.version = version
        self.bank = (try? QuestionBankLoader().load(version: version)) ?? []
        let testConfiguration = TestConfiguration.all.first { $0.version == version }!
        _state = State(
            initialValue: MockTestState(
                questions: selectQuestions(
                    from: bank, maximum: testConfiguration.maximumQuestionsAsked,
                    shuffleEnabled: configuration.shuffleQuestions),
                maximumQuestionsAsked: testConfiguration.maximumQuestionsAsked,
                passingScore: testConfiguration.passingScore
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
                            "\(String(localized: "mocktestSessionContentUnavailableMessagePrefix"))\(version.displayName) \(String(localized: "mocktestSessionContentUnavailableMessageSuffixEmpty"))"
                    )
                    .padding(24)
                }
            } else if state.isComplete {
                MockTestResultView(
                    configuration: configuration,
                    state: state,
                    session: session,
                    missedQuestions: missedQuestions,
                    userAnswers: missedAnswers,
                    reviewRows: reviewRows,
                    onFinish: { finishTest() }
                )
            } else {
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
                        QuestionCard(question: state.currentQuestion!)

                        if let review = review {
                            VStack(alignment: .leading, spacing: 12) {
                                SessionFeedbackIndicator(answer: review)
                                if review.needsOfficialAnswerReveal,
                                    let question = state.currentQuestion
                                {
                                    revealButton(question: question)
                                    if showOfficialAnswer {
                                        // Reveal shows the effective official answer (resolved
                                        // downloaded data or manual override; spec T2/T3).
                                        let effective = effectiveQuestion(for: question)
                                        AcceptedAnswerCard(question: effective)
                                        if OfficialAnswerResolver.canOverrideAnswer(question) {
                                            editOfficialAnswerButton {
                                                editingQuestion = effective
                                            }
                                        }
                                    }
                                }
                                if !review.isCorrect {
                                    skipButton
                                }
                            }
                        } else if currentQuestionMode == .text {
                            // S1/S2: text mode only — the selection (tile) branch has no mic.
                            textAnswerInput
                        } else {
                            let options = currentTileOptions
                            VStack(spacing: 12) {
                                ForEach(options.indices, id: \.self) { index in
                                    SelectionTile(
                                        text: options[index],
                                        isSelected: selectedOptionIndexes.contains(index)
                                    ) { tileToggled(index) }
                                }
                            }
                        }
                    }
                    .padding(20)
                }

                VStack(spacing: 0) {
                    Divider()
                    if review != nil {
                        PrimaryActionButton(
                            title: state.isComplete
                                ? "mocktestSessionSeeResults" : "mocktestSessionNext",
                            systemImage: state.isComplete ? "flag.checkered" : "arrow.forward"
                        ) {
                            advance()
                        }
                    } else {
                        PrimaryActionButton(
                            title: "mocktestSessionRecordAnswer",
                            systemImage: "checkmark.circle.fill"
                        ) {
                            submit()
                        }
                        .disabled(!isSubmitEnabled)
                        .opacity(isSubmitEnabled ? 1 : 0.5)
                    }
                }
                .padding(20)
                .padding(.bottom, 8)
            }
        }
        .navigationBarBackButtonHidden(true)
        .navigationTitle("mocktestSessionTitle")
        .navigationBarTitleDisplayMode(.inline)
        .background(palette.canvas.ignoresSafeArea())
        .onAppear {
            beginSession()
            sessionCoordinator.setActive(true)
            // S1: the final transcript appends to the answer; the field stays editable.
            dictation.onFinalTranscript = { text in
                answer = SpeechRecognitionManager.appendTranscript(
                    current: answer, transcript: text)
            }
        }
        // F4: when the tab-switch guard ends this session, dismiss it here.
        .onChange(of: sessionCoordinator.isActive) { _, active in
            if !active { endMockTest() }
        }
        .onDisappear {
            // S3: never leave a dictation session running behind the view.
            dictation.stop()
            if let session, session.endedAt == nil {
                endMockTest()
            }
            sessionCoordinator.setActive(false)
        }
        .confirmationDialog(
            "mocktestSessionEndTestConfirm",
            isPresented: $confirmsExit,
            titleVisibility: .visible
        ) {
            Button("mocktestSessionEndTest", role: .destructive) {
                endMockTest()
            }
            Button("mocktestSessionKeepGoing", role: .cancel) {}
        }
        // Manual official-answer edit (spec T3/S2), offered next to the official-answer reveal.
        .sheet(item: $editingQuestion) { question in
            OfficialAnswerEditSheet(question: question) { text in
                saveAnswerOverride(for: question, text: text)
            }
        }
        .alert("officialAnswersSaveFailed", isPresented: $overrideSaveFailed) {
            Button("officialAnswersSaveFailedOk", role: .cancel) {}
        }
    }

    /// Stored manual overrides in the resolver's key format. Deterministic ordering shared
    /// with the store (JD-B-002) so legacy duplicate rows cannot change what is displayed.
    private var overrideSnapshots: [String: String] {
        ManualAnswerOverrideStore.map(from: answerOverrides)
    }

    /// The bank with effective official answers applied (spec T2). Used for the missed-question
    /// review and the official-answer reveal; grading receives the same effective content via
    /// `MockTestState.record(_:evaluating:)`.
    private var resolvedBank: [QuestionContent] {
        OfficialAnswerResolver.apply(
            to: bank,
            jurisdictionCode: configuration.jurisdictionCode,
            data: officialAnswers.current,
            overrides: overrideSnapshots
        )
    }

    private func effectiveQuestion(for question: QuestionContent) -> QuestionContent {
        OfficialAnswerResolver.apply(
            to: [question],
            jurisdictionCode: configuration.jurisdictionCode,
            data: officialAnswers.current,
            overrides: overrideSnapshots
        ).first ?? question
    }

    @State private var overrideSaveFailed = false

    private func saveAnswerOverride(for question: QuestionContent, text: String) {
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
            // Never insert when the uniqueness fetch failed: a duplicate row would make the
            // stored answer nondeterministic (JD-B-004). Surface the failure instead of
            // discarding it silently so the learner knows the answer was not stored
            // (JD-A-001/B-003).
            overrideSaveFailed = true
        }
    }

    /// Text-mode answer field with the dictation mic, the live interim transcript
    /// and the non-blocking failure note (S1, S2, S3).
    @ViewBuilder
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

    private var textAnswerInput: some View {
        VStack(alignment: .leading, spacing: 8) {
            // S3: dedicated dictation start/stop feedback (cue banner).
            DictationCueBanner(isActive: dictation.isDictating, showsStoppedFlash: stoppedFlash)
            if dictation.isAvailable {
                HStack {
                    // S1/D4: explicit per-session voice/text toggle.
                    InputModeToggleButton(mode: state.inputMode) { state.toggleInputMode() }
                    Spacer()
                    MicButton(isActive: dictation.isDictating) {
                        let resolved = state.currentQuestion.map { current in
                            resolvedBank.first { $0.stableID == current.stableID } ?? current
                        }
                        let expected = resolved.flatMap {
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
            dictationStatus
        }
        .onChange(of: dictation.isDictating) { _, isNowDictating in
            cueChanged(isNowDictating: isNowDictating)
        }
    }

    /// Live interim transcript prefixed for VoiceOver (S1).
    private var dictationListeningText: String {
        String(localized: "voiceDictationListeningPrefix") + dictation.interimTranscript
    }

    /// Live interim transcript plus the last non-blocking dictation note (S1, S3).
    @ViewBuilder
    private var dictationStatus: some View {
        if !dictation.interimTranscript.isEmpty {
            Text(dictationListeningText)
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

    private func editOfficialAnswerButton(action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: "pencil")
                    .font(.subheadline.bold())
                    .foregroundStyle(palette.ink)
                Text("officialAnswersEditTitle")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(palette.ink)
                Spacer()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(palette.surface, in: RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.bordered)
        .tint(palette.primary)
        .accessibilityLabel(String(localized: "officialAnswersEditTitle"))
    }

    private var missedQuestions: [QuestionContent] {
        // Resolved content flows into the targeted-review session too (spec T2).
        let bankByID = Dictionary(uniqueKeysWithValues: resolvedBank.map { ($0.stableID, $0) })
        return state.answers
            .filter { !$0.isCorrect }
            .compactMap { bankByID[$0.questionStableID] }
    }

    private var missedAnswers: [String: String] {
        state.answers
            .filter { !$0.isCorrect }
            .reduce(into: [String: String]()) { acc, answer in
                acc[answer.questionStableID] = answer.response
            }
    }

    /// Question review rows for the result view (odd/tasks/mock-test-review-window-ios.md).
    /// Same resolution pattern as `missedQuestions`: `resolvedBank` content per stableID, with
    /// the stored question as fallback. The verdict itself comes from the recorded answer —
    /// the builder never re-grades (J3).
    private var reviewRows: [MockTestReviewRow] {
        let bankByID = Dictionary(uniqueKeysWithValues: resolvedBank.map { ($0.stableID, $0) })
        return buildMockTestReviewRows(state: state) { question in
            (bankByID[question.stableID] ?? question).acceptedAnswerVariants
        }
    }

    private var currentQuestionMode: QuestionContent.AnswerInputMode {
        state.currentQuestion?.answerInputMode ?? .text
    }

    private var currentTileOptions: [String] {
        guard let question = state.currentQuestion else { return [] }
        let accepted = question.acceptedAnswerVariants
        let distractors = QuestionContent.distractorOptions(for: question, from: bank)
        let combined = accepted + distractors
        var rng = SeededShuffle(seed: QuestionContent.shuffleSeed(for: question.stableID))
        return combined.shuffled(using: &rng)
    }

    private var requiredAnswerCount: Int {
        if case .exactly(let value) = state.currentQuestion?.answerCardinality {
            return value
        }
        return 1
    }

    private var answerText: String {
        if currentQuestionMode == .text {
            return answer
        }
        let options = currentTileOptions
        let chosen = selectedOptionIndexes.compactMap { index in
            index >= 0 && index < options.count ? options[index] : nil
        }
        return chosen.joined(separator: " ")
    }

    private var isSubmitEnabled: Bool {
        guard state.currentQuestion != nil else { return false }
        if currentQuestionMode == .text {
            return !answer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        return selectedOptionIndexes.count == requiredAnswerCount
    }

    private var progressFraction: Double {
        let total = state.maximumQuestionsAsked
        guard total > 0 else { return 0 }
        return Double(min(state.currentIndex + 1, total)) / Double(total)
    }

    private func tileToggled(_ index: Int) {
        guard state.currentQuestion != nil else { return }
        let required = requiredAnswerCount
        if required == 1 {
            selectedOptionIndexes = [index]
            return
        }
        if selectedOptionIndexes.contains(index) {
            selectedOptionIndexes.removeAll { $0 == index }
        } else if selectedOptionIndexes.count < required {
            selectedOptionIndexes.append(index)
        }
    }

    private func beginSession() {
        guard session == nil else { return }
        let newSession = StudySession(
            mode: .mockTest,
            testVersion: version,
            deckStableIDs: state.questions.map(\.stableID)
        )
        modelContext.insert(newSession)
        session = newSession
    }

    /// Ends the mock-test session (persisting it if any answers were recorded, otherwise
    /// deleting it), then dismisses the view. Shared by the close button and the tab-switch guard.
    private func endMockTest() {
        if state.answers.isEmpty {
            if let session { modelContext.delete(session) }
        } else {
            session?.endedAt = .now
        }
        try? modelContext.save()
        dismiss()
    }

    private func submit() {
        // S3: the answer field (and its mic) is replaced by the review card.
        dictation.stop()
        let response = answerText
        guard !response.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        // AnswerEvaluator grades against the effective content (resolved official answer);
        // with no jurisdiction/data/override this is the original bank question unchanged.
        let effective = state.currentQuestion.map { effectiveQuestion(for: $0) }
        if yoloEnabled {
            // S4/D2/D3: yolo records and advances atomically — no review window;
            // persistence mirrors the continue flow (JD #56).
            guard let recorded = state.record(response, evaluating: effective) else { return }
            recordAttempt(for: recorded)
            selectedOptionIndexes = []
            answer = ""
            advance()
            return
        }
        guard let recorded = state.record(response, evaluating: effective) else {
            selectedOptionIndexes = []
            answer = ""
            return
        }
        recordAttempt(for: recorded)
        selectedOptionIndexes = []
        answer = ""

        review = recorded
    }

    private func recordAttempt(for answerRecorded: MockTestAnswer) {
        let record = QuestionAttempt(
            questionStableID: answerRecorded.questionStableID,
            testVersion: version,
            answerText: answerRecorded.response,
            wasCorrect: answerRecorded.isCorrect,
            answeredAt: answerRecorded.answeredAt
        )
        session?.attempts.append(record)
        if case .complete = state.phase {
            session?.endedAt = .now
        }
        try? modelContext.save()
    }

    private func advance() {
        // S3: the next question starts with a clean field and no live session.
        dictation.stop()
        review = nil
        state.advance()
        session?.currentIndex = state.currentIndex
        answer = ""
        selectedOptionIndexes = []
    }

    private func skipQuestion() {
        dictation.stop()
        let skipped = state.skip()
        // Mirror the skip into the persisted session so "defer to review" survives relaunch.
        if skipped, let question = state.currentQuestion, let session {
            if !session.skippedStableIDs.contains(question.stableID) {
                session.skippedStableIDs.append(question.stableID)
            }
        }
        review = nil
        session?.currentIndex = state.currentIndex
        answer = ""
        selectedOptionIndexes = []
    }

    private func revealButton(question: QuestionContent) -> some View {
        Button {
            withAnimation { showOfficialAnswer.toggle() }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: showOfficialAnswer ? "chevron.down" : "chevron.right")
                    .font(.subheadline.bold())
                    .foregroundStyle(palette.ink)
                Text(
                    showOfficialAnswer
                        ? "mocktestSessionHideOfficialAnswer" : "mocktestSessionShowOfficialAnswer"
                )
                .font(.subheadline.weight(.medium))
                .foregroundStyle(palette.ink)
                Spacer()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(palette.surface, in: RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.bordered)
        .tint(palette.primary)
    }

    private var skipButton: some View {
        Button {
            withAnimation { skipQuestion() }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "arrow.counterclockwise")
                    .font(.subheadline.bold())
                    .foregroundStyle(palette.ink)
                Text("mocktestSessionSkipQuestion")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(palette.ink)
                Spacer()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(palette.surface, in: RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.bordered)
        .tint(palette.warning)
    }

    private func finishTest() {
        session?.endedAt = .now
        try? modelContext.save()
        dismiss()
    }
}
