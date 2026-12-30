import SwiftData
import SwiftUI
import SwiftyCitizenCore
import SwiftyCitizenNetworking

struct SessionProgressHeader: View {
    let progressText: String
    let onClose: () -> Void

    @Environment(ThemeManager.self) private var themeManager
    private var palette: AppPalette { themeManager.palette }

    var body: some View {
        HStack {
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.body.weight(.semibold))
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("studyFlashcardCloseSession")

            Spacer()

            Text(progressText)
                .font(.headline)
                .monospacedDigit()
                .foregroundStyle(palette.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .accessibilityLabel(
                    "\(String(localized: "studyFlashcardProgressPrefix"))\(progressText)")
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
    }
}

struct FlashcardSessionHeader: View {
    let progressText: String
    let fraction: Double
    let currentBox: Int
    /// Stable ID of the question being studied; nil hides the bookmark toggle.
    let bookmarkStableID: String?
    var isBookmarked: Bool = false
    var onToggleBookmark: () -> Void = {}
    var onClose: () -> Void = {}

    @Environment(ThemeManager.self) private var themeManager
    private var palette: AppPalette { themeManager.palette }

    var body: some View {
        // ponytail: compact session header — less padding/spacing and a thinner bar so it does not crowd the small card screen.
        VStack(spacing: 6) {
            HStack(spacing: 8) {
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(palette.ink)
                        .frame(width: 40, height: 40)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("studyFlashcardCloseSession")

                Text(progressText)
                    .font(CivicText.labelSM.font)
                    .monospacedDigit()
                    .foregroundStyle(palette.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                Spacer()

                // ponytail: box/mastery indicator moved up here (number + flame) to use the empty top-right and free the bottom card.
                HStack(spacing: 2) {
                    Text("\(currentBox)")
                        .font(CivicText.labelSM.font.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(palette.primary)
                    Image(systemName: "flame.fill")
                        .font(CivicText.labelSM.font)
                        .foregroundStyle(palette.warning)
                }
                .accessibilityLabel(
                    "\(String(localized: "studyFlashcardLeitnerBoxPrefix"))\(currentBox)")

                // ponytail: bookmark toggle at the far right so the learner can save the
                // current question without leaving the session.
                if bookmarkStableID != nil {
                    Button(action: onToggleBookmark) {
                        // ponytail: outline glyph (bookmark_border) at labelSM (11pt) is too thin to
                        // read on the canvas; headlineSM keeps the unselected state visible while
                        // bookmark.fill stays distinct when saved.
                        Image(systemName: isBookmarked ? "bookmark.fill" : "bookmark")
                            .font(CivicText.headlineSM.font)
                            .foregroundStyle(isBookmarked ? palette.primary : palette.dimmed)
                            .frame(width: 40, height: 40)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel(String(localized: "studyFlashcardBookmark"))
                }
            }
            .padding(.horizontal, 20)

            ProgressView(value: fraction)
                .progressViewStyle(.linear)
                .tint(palette.primary)
                .frame(height: 4)
                .padding(.horizontal, 20)
                .accessibilityLabel("studyFlashcardHeaderProgress")
        }
        .padding(.top, 8)
        .padding(.bottom, 4)
    }
}

struct SpeakerButton: View {
    let textToSpeak: String
    let idleLabelKey: String
    @ObservedObject var speechManager: SpeechManager
    @Environment(ThemeManager.self) private var themeManager
    private var palette: AppPalette { themeManager.palette }

    var body: some View {
        Button {
            speechManager.isSpeaking ? speechManager.stop() : speechManager.speak(textToSpeak)
        } label: {
            Image(systemName: speechManager.isSpeaking ? "speaker.wave.2.fill" : "speaker.fill")
                .font(.subheadline)
                .frame(width: 40, height: 44)
                .contentShape(Rectangle())
                .accessibilityLabel(
                    speechManager.isSpeaking
                        ? String(localized: "studyFlashcardStop")
                        : NSLocalizedString(idleLabelKey, comment: "")
                )
        }
        .buttonStyle(.borderless)
    }
}

struct QuestionCard: View {
    let question: QuestionContent
    // Optional so QuestionCard can be shared by flows without TTS (e.g. MockTestSessionView).
    // Plain stored optional (not @ObservedObject — an Optional can't be a property wrapper): the
    // flashcard session injects its SpeechManager and other callers omit it (init defaults nil); the
    // child SpeakerButton owns the observation of isSpeaking, so QuestionCard only needs to know if one is present.
    let speechManager: SpeechManager?

    @Environment(ThemeManager.self) private var themeManager
    private var palette: AppPalette { themeManager.palette }

    init(question: QuestionContent, speechManager: SpeechManager? = nil) {
        self.question = question
        self.speechManager = speechManager
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("\(String(localized: "studyFlashcardQuestionPrefix"))\(question.stableID)")
                .font(CivicText.labelSM.font.weight(.semibold))
                .foregroundStyle(palette.dimmed)

            HStack(alignment: .top, spacing: 6) {
                Image(systemName: "tag")
                    .font(CivicText.labelSM.font)
                    .accessibilityHidden(true)
                Text(question.topic)
                    .font(CivicText.labelSM.font)
                    .foregroundStyle(palette.dimmed)
            }

            HStack(alignment: .top, spacing: 6) {
                Text(question.officialQuestion)
                    .font(CivicText.headlineLG.font)
                    .foregroundStyle(palette.ink)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)

                if let speechManager {
                    SpeakerButton(
                        textToSpeak: question.officialQuestion,
                        idleLabelKey: "studyFlashcardSpeakQuestion",
                        speechManager: speechManager
                    )
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.md)
        .cardStyle()
        .accessibilityElement(children: .combine)
    }
}

struct AnswerCard: View {
    let question: QuestionContent
    let notice: String?
    let userAnswer: String?
    let grading: Bool
    // Plain stored value (the child SpeakerButton owns @ObservedObject + isSpeaking); AnswerCard only
    // forwards the manager it is given. The flashcard session always injects one.
    let speechManager: SpeechManager
    /// Manual-override edit affordance (spec T3/S2). nil hides the pencil: only questions that
    /// still show an official placeholder and map to a schema field may be edited.
    let onEditAnswer: (() -> Void)?

    @Environment(ThemeManager.self) private var themeManager
    private var palette: AppPalette { themeManager.palette }

    init(
        question: QuestionContent,
        notice: String?,
        userAnswer: String?,
        grading: Bool,
        speechManager: SpeechManager,
        onEditAnswer: (() -> Void)? = nil
    ) {
        self.question = question
        self.notice = notice
        self.userAnswer = userAnswer
        self.grading = grading
        self.speechManager = speechManager
        self.onEditAnswer = onEditAnswer
    }

    private var presentation: AnswerPresentation {
        AnswerEvaluator.presentation(for: userAnswer, against: question)
    }

    static func hasExplanation(_ question: QuestionContent) -> Bool { question.explanation != nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if grading {
                switch presentation.verdict {
                case .correct:
                    verdictColumn(yourColor: palette.success, yourImage: "checkmark.seal.fill")
                case .partial:
                    verdictColumn(
                        yourColor: palette.warning, yourImage: "exclamationmark.triangle.fill")
                case .incorrect:
                    comparisonColumn
                case .unanswered:
                    officialVariants(success: false)
                }
            } else {
                plainComparison
            }

            explanationBlock()

            if let notice, !notice.isEmpty {
                Text(notice)
                    .font(.footnote)
                    .foregroundStyle(palette.warning)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if question.isJurisdictionDependent {
                notice(
                    systemImage: "location",
                    text: String(localized: "studyFlashcardAnswerDependsNotice")
                )
            }

            if case .exactly(let count) = question.answerCardinality, count > 1 {
                notice(
                    systemImage: "number",
                    text:
                        "\(String(localized: "studyFlashcardProvidePrefix"))\(count) \(String(localized: "commonOf"))\(String(localized: "studyFlashcardAnswersShownSuffix"))"
                )
            }

            SourceBadge(question: question)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.md)
        .cardStyle()
        .accessibilityElement(children: .combine)
    }

    private func verdictColumn(yourColor: Color, yourImage: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            officialVariants(success: true)
            answerBlock(
                title: "studyFlashcardYourAnswer",
                text: presentation.yourAnswer ?? "",
                systemImage: yourImage,
                color: yourColor
            )
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var plainComparison: some View {
        VStack(alignment: .leading, spacing: 12) {
            answerBlock(
                title: "studyFlashcardYourAnswer",
                text: userAnswer ?? "",
                systemImage: "pencil",
                color: palette.dimmed
            )
            .frame(maxWidth: .infinity, alignment: .leading)
            officialVariants(success: true)
        }
    }

    private var comparisonColumn: some View {
        HStack(alignment: .top, spacing: 12) {
            answerBlock(
                title: "studyFlashcardYourAnswer",
                text: presentation.yourAnswer ?? "",
                systemImage: "xmark.circle.fill",
                color: palette.danger
            )
            .frame(maxWidth: .infinity, alignment: .leading)
            officialVariants(success: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func officialVariants(success: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "checkmark.seal.fill")
                    .font(CivicText.labelSM.font)
                    .foregroundStyle(palette.primary)
                    .accessibilityHidden(true)
                Text("studyFlashcardOfficialAnswer")
                    .font(CivicText.labelSM.font.weight(.semibold))
                    .foregroundStyle(palette.ink)

                // Edit affordance near the official-answer reveal (spec T3/S2).
                if let onEditAnswer {
                    Spacer()
                    Button(action: onEditAnswer) {
                        Image(systemName: "pencil")
                            .font(CivicText.labelSM.font)
                            .foregroundStyle(palette.dimmed)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel(String(localized: "officialAnswersEditTitle"))
                }
            }

            ForEach(Array(question.acceptedAnswerVariants.enumerated()), id: \.offset) { variant in
                HStack(alignment: .top, spacing: 8) {
                    if question.acceptedAnswerVariants.count > 1 {
                        Image(systemName: "checkmark")
                            .font(.footnote.bold())
                            .foregroundStyle(success ? palette.success : palette.ink)
                            .accessibilityHidden(true)
                    }
                    Text(variant.element)
                        .font(.body.weight(.medium))
                        .foregroundStyle(palette.ink)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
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

    private func notice(systemImage: String, text: String) -> some View {
        Label(text, systemImage: systemImage)
            .font(.footnote)
            .foregroundStyle(palette.dimmed)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func explanationBlock() -> some View {
        if let explanation = question.explanation, !explanation.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    // Distinct study-aid icon; avoid translate/globe/checkmark/sparkles.
                    Image(systemName: "book.closed")
                        .font(CivicText.labelSM.font)
                        .foregroundStyle(palette.dimmed)
                        .accessibilityHidden(true)
                    Text("studyFlashcardExplanation")
                        .font(CivicText.labelSM.font.weight(.semibold))
                        .foregroundStyle(palette.dimmed)
                    Spacer()
                    SpeakerButton(
                        textToSpeak: explanation, idleLabelKey: "studyFlashcardSpeakExplanation",
                        speechManager: speechManager)
                }
                Text(explanation)
                    .font(.footnote)
                    .foregroundStyle(palette.dimmed)
                    .textSelection(.enabled)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.sm)
            .accessibilityElement(children: .combine)
            .accessibilityLabel(String(localized: "studyFlashcardExplanationAid"))
        }
    }
}

struct SourceBadge: View {
    let question: QuestionContent

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("studyFlashcardSource")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.tertiary)
            if let host = question.sourceURL?.host {
                Text(host)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .textSelection(.enabled)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityLabel(
            "\(String(localized: "studyFlashcardSourcePrefix"))\(question.sourceURL?.host ?? "unknown")"
        )
    }
}

struct SelfAssessmentControl: View {
    let onSelect: (SelfAssessment) -> Void
    let currentBox: Int

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(ThemeManager.self) private var themeManager
    private var palette: AppPalette { themeManager.palette }

    var body: some View {
        Group {
            if dynamicTypeSize >= .accessibility3 {
                VStack(spacing: 10) { assessmentButtons }
            } else {
                HStack(spacing: 10) { assessmentButtons }
            }
        }
        .padding(.md)
        .cardStyle()
    }

    private var assessmentButtons: some View {
        ForEach(SelfAssessment.allCases, id: \.self) { assessment in
            gradeButton(assessment)
        }
    }

    private func gradeLabel(_ assessment: SelfAssessment) -> String {
        switch assessment {
        case .again, .hard:
            return assessment.displayName
        case .gotIt:
            return String(localized: "studyFlashcardMasteredLabel")
        }
    }

    private func gradeButton(_ assessment: SelfAssessment) -> some View {
        Button {
            onSelect(assessment)
        } label: {
            VStack(spacing: 0) {
                // ponytail: drop the per-button SF Symbol and the interval text ("< 1 min", "In 1 days") — just the grade label reads clearer on this small screen.
                Text(gradeLabel(assessment))
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
        .tint(palette.tint(for: assessment))
        .accessibilityLabel(
            "\(String(localized: "studyFlashcardIAnsweredPrefix"))\(gradeLabel(assessment))")
    }
}

struct FlashcardSessionView: View {
    /// S4/D3: opt-in yolo session flow; default off keeps the continue-button flow.
    @AppStorage("yoloSessionModeEnabled") private var yoloEnabled = false
    let configuration: OnboardingConfiguration
    let mode: StudyMode
    let initialQuestions: [QuestionContent]
    let resumeSession: StudySession?
    let userAnswers: [String: String]

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(ThemeManager.self) private var themeManager
    @Environment(SessionActivityCoordinator.self) private var sessionCoordinator
    @Environment(OfficialAnswersService.self) private var officialAnswers
    private var palette: AppPalette { themeManager.palette }
    @Query private var bookmarks: [Bookmark]
    @Query private var answerOverrides: [ManualAnswerOverride]
    @State private var editingQuestion: QuestionContent? = nil

    @State private var state: FlashcardState
    @State private var session: StudySession?
    @State private var confirmsExit = false
    @State private var draftAnswer: String = ""

    @StateObject private var speechManager = SpeechManager()
    /// Voice answer dictation (odd/tasks/voice-answer-recognition-ios.md T1).
    @StateObject private var dictation = SpeechRecognitionManager()

    init(
        configuration: OnboardingConfiguration,
        mode: StudyMode = .flashcards,
        questions: [QuestionContent]? = nil,
        resumeSession: StudySession? = nil,
        userAnswers: [String: String] = [:]
    ) {
        self.configuration = configuration
        self.mode = mode
        self.resumeSession = resumeSession
        self.userAnswers = userAnswers

        if let resumeSession,
            let resumed = resumeFlashcardState(
                deckStableIDs: resumeSession.deckStableIDs,
                currentIndex: resumeSession.currentIndex,
                attempts: resumeSession.attempts.compactMap { $0.flashcardAttemptRecord },
                deckQuestions: questions ?? []
            )
        {
            self.initialQuestions = resumed.questions
            _state = State(initialValue: resumed)
        } else {
            let questions = questions ?? Self.loadedQuestions(for: configuration)
            self.initialQuestions = questions
            _state = State(initialValue: FlashcardState(questions: questions))
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            if initialQuestions.isEmpty {
                ScrollView {
                    EmptyStateView(
                        systemImage: "rectangle.stack",
                        title: "studyFlashcardNothingToReview",
                        message: "studyFlashcardNothingToReviewMessage"
                    )
                    .padding(24)
                }
            } else if state.isComplete {
                // Honest post-session summary: map each attempt's stableID -> question.topic and
                // aggregate weak cards per topic, then offer one next action (the low-accuracy queue).
                let weakTopics = SessionWeakTopics.compute(
                    attempts: state.attempts, questions: state.questions)
                SessionSummaryView(
                    answeredCount: state.answeredCount,
                    assessments: state.attempts.map(\.assessment),
                    weakTopics: weakTopics,
                    configuration: configuration,
                    weakStableIDs: SessionWeakTopics.weakStableIDs(
                        attempts: state.attempts, questions: state.questions),
                    onFinish: finishSession
                )
            } else {
                VStack(spacing: 0) {
                    FlashcardSessionHeader(
                        progressText: state.progressText,
                        fraction: progressFraction,
                        currentBox: state.currentBox,
                        bookmarkStableID: state.currentQuestion?.stableID,
                        isBookmarked: isCurrentQuestionBookmarked,
                        onToggleBookmark: { toggleCurrentBookmark() },
                        onClose: { confirmsExit = true }
                    )

                    ScrollView {
                        VStack(spacing: 16) {
                            if let question = state.currentQuestion {
                                QuestionCard(question: question, speechManager: speechManager)

                                if !state.isRevealed {
                                    answerInput
                                }

                                if state.isRevealed {
                                    let answerForQuestion =
                                        userAnswers[question.stableID] ?? state.currentAnswer
                                    // Display and grading use the effective question: resolved
                                    // official answer (downloaded data or manual override) when
                                    // available, otherwise the original bank content (spec T2).
                                    let effective = effectiveQuestion(for: question)
                                    AnswerCard(
                                        question: effective,
                                        notice: nil,
                                        userAnswer: answerForQuestion,
                                        grading: userAnswers[question.stableID] != nil,
                                        speechManager: speechManager,
                                        onEditAnswer: OfficialAnswerResolver.canOverrideAnswer(
                                            question)
                                            ? { editingQuestion = effective }
                                            : nil
                                    )
                                }
                            }
                        }
                        .padding(20)
                    }

                    controls
                }
            }
        }
        .navigationBarBackButtonHidden(true)
        .navigationTitle(mode.displayName)
        .navigationBarTitleDisplayMode(.inline)
        .background(palette.canvas.ignoresSafeArea())
        .onAppear {
            beginOrResumeSession()
            sessionCoordinator.setActive(true)
            // S1: the final transcript appends to the draft; the field stays editable.
            dictation.onFinalTranscript = { text in
                draftAnswer = SpeechRecognitionManager.appendTranscript(
                    current: draftAnswer, transcript: text)
            }
        }
        // F4: when the tab-switch guard ends this session, dismiss it here.
        .onChange(of: sessionCoordinator.isActive) { _, active in
            if !active {
                endSession()
                dismiss()
            }
        }
        .onDisappear {
            // S3: never leave a dictation session running behind the view.
            dictation.stop()
            if let session, session.endedAt == nil {
                endSession()
            }
            sessionCoordinator.setActive(false)
        }
        .alert(
            "studyFlashcardEndSessionConfirm",
            isPresented: $confirmsExit,
            actions: {
                Button("studyFlashcardEndSession", role: .destructive) {
                    endSession()
                    dismiss()
                }
                Button("studyFlashcardKeepStudying", role: .cancel) {}
            }
        )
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

    /// The question as it should be displayed and graded (spec T2): resolved official answer
    /// when jurisdiction + data (or an override) exist, otherwise the original bank content.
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

    @ViewBuilder
    private var controls: some View {
        VStack(spacing: 0) {
            Divider()
            if state.isRevealed {
                SelfAssessmentControl(
                    onSelect: { assessment in record(assessment) }, currentBox: state.currentBox)
            } else if yoloEnabled {
                // S4/D2/D3/D5: yolo auto-grades the recorded answer and advances;
                // no reveal, no self-assessment, no second chance.
                PrimaryActionButton(
                    title: "studyFlashcardYoloNext", systemImage: "arrow.forward",
                    enabled: state.canSubmitAnswer(
                        interimTranscript: dictation.interimTranscript),
                    showsCommitCheck: showsCommitCheck
                ) {
                    // JD #57 A-002/B-002: capture the live interim before stop()
                    // cancels the session, so the spoken answer survives submission.
                    commitInterimForSubmit()
                    dictation.stop()
                    // Persist like the reveal path (JD #56): attempts, progress and
                    // completion belong to the yolo contract too; grading uses the
                    // effective question and the draft is cleared per submission.
                    if let attempt = state.submitYoloAnswer(
                        effective: state.currentQuestion.map { effectiveQuestion(for: $0) }
                    ) {
                        persistAttempt(attempt)
                    }
                }
            } else {
                PrimaryActionButton(
                    title: "studyFlashcardRevealAnswer", systemImage: "eye",
                    enabled: state.canSubmitAnswer(
                        interimTranscript: dictation.interimTranscript),
                    showsCommitCheck: showsCommitCheck
                ) {
                    // S3: the answer field (and its mic) goes away on reveal.
                    // JD #57 A-002/B-002: capture the live interim before stop().
                    commitInterimForSubmit()
                    dictation.stop()
                    state.reveal()
                }
            }
        }
        .padding(20)
        .padding(.bottom, 8)
    }

    private var progressFraction: Double {
        let total = state.questions.count
        guard total > 0 else { return 0 }
        return Double(min(state.currentIndex + 1, total)) / Double(total)
    }

    private var activeVersionRawValue: String? {
        configuration.selectedTestVersion?.rawValue
    }

    /// Stable IDs of bookmarked questions for the active test version. Version scoping
    /// lives here (SwiftData query); the pure builder never touches SwiftData.
    private var bookmarkedStableIDs: Set<String> {
        guard let raw = activeVersionRawValue else { return [] }
        return Set(bookmarks.filter { $0.testVersionRawValue == raw }.map(\.questionStableID))
    }

    private var isCurrentQuestionBookmarked: Bool {
        guard let id = state.currentQuestion?.stableID else { return false }
        return bookmarkedStableIDs.contains(id)
    }

    /// Adds or removes the bookmark for the question currently on screen.
    private func toggleCurrentBookmark() {
        guard let version = configuration.selectedTestVersion,
            let stableID = state.currentQuestion?.stableID
        else { return }
        let raw = version.rawValue
        if let existing = bookmarks.first(where: {
            $0.questionStableID == stableID && $0.testVersionRawValue == raw
        }) {
            modelContext.delete(existing)
        } else {
            modelContext.insert(Bookmark(questionStableID: stableID, testVersion: version))
        }
        try? modelContext.save()
    }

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
            HStack(alignment: .center, spacing: 8) {
                Text("studyFlashcardYourAnswer")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(palette.dimmed)
                Spacer()
                // S1/D4: explicit per-session voice/text toggle.
                if dictation.isAvailable {
                    // Parity with mock test / interview: without a recognizer the
                    // voice mode would hide the typed field with no mic (JD-A-002).
                    InputModeToggleButton(mode: state.inputMode) { state.toggleInputMode() }
                }
                // S1/S2: the mic renders only when the platform can dictate.
                if dictation.isAvailable {
                    MicButton(isActive: dictation.isDictating) {
                        let expected = state.currentQuestion.map {
                            AnswerRecordingCap.expectedText(for: $0.acceptedAnswerVariants)
                        }
                        dictation.toggle(expectedAnswerText: expected)
                    }
                }
            }
            // Direction 04 (T3): the voice feedback surface. In voice mode the
            // committed card, the live caret line and the cap notice animate
            // between the four states; reduced motion snaps to the composed end
            // state. S1/D4: the typed field hides while the session is in voice
            // mode, and the committed transcript stays visible in its place.
            if state.inputMode == .voice {
                if !draftAnswer.isEmpty {
                    CommittedTranscriptCard(text: draftAnswer)
                }
                liveInterimLine
            } else {
                TextField("studyFlashcardOptionalPractice", text: $draftAnswer, axis: .vertical)
                    .multilineTextAlignment(.leading)
                    .lineLimit(1...4)
                    .padding(12)
                    .background(palette.canvas, in: RoundedRectangle(cornerRadius: 12))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(palette.dimmed.opacity(0.3), lineWidth: 1)
                    )
                liveInterimLine
            }
            // Direction 04 (T3): the cap notice slides in when the recording cap
            // committed the tail — in BOTH input modes, because the cap ends the
            // session wherever the mic runs.
            if voiceFeedbackState == .capped {
                CapNotice()
            }
            // S3: non-blocking failure note (the cap notice renders above).
            dictationStatus
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // Direction 04 (T3): state transitions animate the surface; with
        // reduced motion the animation is nil and everything snaps.
        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: voiceFeedbackState)
        .onChange(of: dictation.isDictating) { _, isNowDictating in
            cueChanged(isNowDictating: isNowDictating)
        }
        // JD #57 A-001/B-001: keep the session state in sync with the draft so the
        // submit gate sees typed text and finalized transcripts, not just view state.
        .onChange(of: draftAnswer) { _, newValue in
            state.recordAnswer(newValue)
        }
    }

    /// JD #57 A-002/B-002: fold the live interim transcript into the draft and the
    /// session state before `dictation.stop()` cancels the session (stop() discards
    /// uncommitted interims by design), so submitting mid-dictation keeps the answer.
    private func commitInterimForSubmit() {
        draftAnswer = SpeechRecognitionManager.appendTranscript(
            current: draftAnswer, transcript: dictation.interimTranscript)
        state.recordAnswer(draftAnswer)
    }

    /// Direction 04 (T3): the feedback state driving the voice surface motion.
    /// The committed answer is the session's own submit gate (canSubmitAnswer)
    /// with no live interim folded in.
    private var voiceFeedbackState: VoiceFeedbackState {
        VoiceFeedback.state(
            isDictating: dictation.isDictating,
            hasCommittedAnswer: state.canSubmitAnswer(interimTranscript: ""),
            notice: dictation.notice)
    }

    /// The submit check draws once the answer is committed (or the cap kept it).
    private var showsCommitCheck: Bool {
        voiceFeedbackState == .committed || voiceFeedbackState == .capped
    }

    /// S1: the live interim transcript line — shown while dictation runs or text
    /// is pending — with the blinking caret and the polite VoiceOver live region.
    @ViewBuilder
    private var liveInterimLine: some View {
        if dictation.isDictating || !dictation.interimTranscript.isEmpty {
            InterimTranscriptLine(
                text: dictation.interimTranscript, showsCaret: dictation.isDictating)
        }
    }

    /// The last non-blocking dictation note other than the cap notice (S3). The
    /// cap notice renders as the sliding CapNotice inside the feedback surface
    /// (Direction 04, T3), not here.
    @ViewBuilder
    private var dictationStatus: some View {
        if let notice = dictation.notice, notice != .timeLimitReached {
            Text(notice.message)
                .font(.footnote)
                .foregroundStyle(palette.warning)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private static func loadedQuestions(for configuration: OnboardingConfiguration)
        -> [QuestionContent]
    {
        guard let version = configuration.selectedTestVersion else { return [] }
        guard let testConfiguration = configuration.testConfiguration else { return [] }
        let loaded = (try? QuestionBankLoader().load(version: version)) ?? []
        return selectQuestions(
            from: loaded,
            maximum: testConfiguration.maximumQuestionsAsked,
            shuffleEnabled: configuration.shuffleQuestions
        )
    }

    private func beginOrResumeSession() {
        if let existing = resumeSession,
            existing.mode == mode,
            existing.isComplete == false,
            session == nil
        {
            session = existing
            return
        }
        guard session == nil,
            let version = configuration.selectedTestVersion
        else { return }
        let newSession = StudySession(
            mode: mode,
            testVersion: version,
            deckStableIDs: initialQuestions.map(\.stableID)
        )
        modelContext.insert(newSession)
        session = newSession
    }

    private func record(_ assessment: SelfAssessment) {
        let attempt = state.assess(assessment)
        guard let attempt else {
            draftAnswer = ""
            return
        }
        persistAttempt(attempt)
    }

    /// Shared persistence for reveal and yolo submissions (JD #56): QuestionAttempt
    /// row, session progress, completion timestamp, draft reset and save.
    private func persistAttempt(_ attempt: FlashcardAttemptRecord) {
        let record = QuestionAttempt(
            questionStableID: attempt.stableID,
            testVersion: attempt.testVersion,
            assessment: attempt.assessment,
            answerText: attempt.answerText,
            boxLevel: attempt.boxLevel
        )
        draftAnswer = ""
        // JD-B-001: the card advanced and the committed tail is gone — the
        // dictation note belongs to the previous card. Clear it so a stale cap
        // notice cannot make the fresh card read `.capped` (false commit check
        // next to a disabled submit button).
        dictation.clearNotice()
        session?.attempts.append(record)
        session?.applyProgress(
            answeredIDs: state.questions.map(\.stableID),
            currentIndex: state.currentIndex
        )

        if state.isComplete {
            session?.endedAt = .now
        }
        try? modelContext.save()
    }

    private func endSession() {
        if state.answeredCount > 0 {
            session?.endedAt = .now
        } else if let session {
            modelContext.delete(session)
        }
        try? modelContext.save()
    }

    private func finishSession() {
        endSession()
        dismiss()
    }
}

#Preview {
    NavigationStack {
        FlashcardSessionView(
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
    .environment(OfficialAnswersService())
    .modelContainer(
        for: [
            SavedOnboardingConfiguration.self, StudySession.self, QuestionAttempt.self,
            Bookmark.self, ManualAnswerOverride.self,
        ], inMemory: true)
}
