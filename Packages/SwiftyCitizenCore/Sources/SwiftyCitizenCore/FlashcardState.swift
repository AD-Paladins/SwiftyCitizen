import Foundation

public struct FlashcardAttemptRecord {
    public let stableID: String
    public let testVersion: USCISTestVersion
    public let assessment: SelfAssessment
    public let answerText: String?
    /// Leitner box this result left the card in (1...`LeitnerScheduler.maxBox`). Defaults to 1.
    public let boxLevel: Int

    public init(
        stableID: String,
        testVersion: USCISTestVersion,
        assessment: SelfAssessment,
        answerText: String?,
        boxLevel: Int = 1
    ) {
        self.stableID = stableID
        self.testVersion = testVersion
        self.assessment = assessment
        self.answerText = answerText
        self.boxLevel = boxLevel
    }
}

public struct FlashcardState {
    public private(set) var questions: [QuestionContent]
    public private(set) var currentIndex: Int
    public private(set) var isRevealed: Bool
    public private(set) var currentAnswer: String?
    public private(set) var attempts: [FlashcardAttemptRecord]
    /// Leitner box per question (stableID -> box). New cards start in box 1.
    public private(set) var boxes: [String: Int]
    /// Submit/continue gate (voice feedback patch): voice mode counts the live interim
    /// transcript because the typed field is hidden; text mode only the field.
    public func canSubmitAnswer(interimTranscript: String = "") -> Bool {
        let hasFieldAnswer = !(currentAnswer?.isEmpty ?? true)
        let hasLiveTranscript =
            !interimTranscript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return inputMode == .voice ? hasFieldAnswer || hasLiveTranscript : hasFieldAnswer
    }

    /// Per-session voice/text input mode (S1 / D4); defaults to `.text`.
    public private(set) var inputMode: SessionInputMode = .text

    public init(questions: [QuestionContent]) {
        self.questions = questions
        self.currentIndex = 0
        self.isRevealed = false
        self.currentAnswer = nil
        self.attempts = []
        self.boxes = Dictionary(uniqueKeysWithValues: questions.map { ($0.stableID, 1) })
    }

    public var currentQuestion: QuestionContent? {
        guard questions.indices.contains(currentIndex) else { return nil }
        return questions[currentIndex]
    }

    /// Current Leitner box for the question in view (1...`LeitnerScheduler.maxBox`).
    public var currentBox: Int {
        guard let id = currentQuestion?.stableID else { return 1 }
        return boxes[id] ?? 1
    }

    public var progressText: String {
        let total = questions.count
        guard total > 0 else { return "0 of 0" }
        return "\(currentIndex + 1) of \(total)"
    }

    public var isComplete: Bool {
        currentIndex >= questions.count
    }

    public var answeredCount: Int {
        attempts.count
    }

    /// Flips the per-session input mode (D4 explicit toggle).
    public mutating func toggleInputMode() {
        inputMode = (inputMode == .text) ? .voice : .text
    }

    public mutating func reveal() {
        guard !isRevealed, !isComplete else { return }
        isRevealed = true
    }

    public mutating func recordAnswer(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        currentAnswer = trimmed.isEmpty ? nil : trimmed
    }

    public mutating func seek(to index: Int) {
        currentIndex = min(max(0, index), questions.count)
        isRevealed = false
        currentAnswer = nil
    }

    public mutating func restore(attempts: [FlashcardAttemptRecord]) {
        guard self.attempts.isEmpty && attempts.allSatisfy({ record in
            questions.contains { $0.stableID == record.stableID }
        }) else { return }
        self.attempts = attempts
        // Later attempts for the same card override earlier ones, so the last box wins.
        for record in attempts {
            boxes[record.stableID] = record.boxLevel
        }
    }

  @discardableResult
   public mutating func assess(_ assessment: SelfAssessment) -> FlashcardAttemptRecord? {
        guard !isComplete, let question = currentQuestion else { return nil }
        switch assessment {
        case .again:
            // A miss is a real signal: persist it (box 1) so the Leitner scheduler, the review
            // decks, and the Progress buckets see it. The card stays in view to be re-answered,
            // so currentIndex does not advance here.
            let attempt = FlashcardAttemptRecord(
                stableID: question.stableID,
                testVersion: question.testVersion,
                assessment: .again,
                answerText: currentAnswer,
                boxLevel: 1
            )
            attempts.append(attempt)
            isRevealed = false
            currentAnswer = nil
            boxes[question.stableID] = 1   // a miss drops the card to box 1
            return attempt
        case .hard, .gotIt:
            // (Yolo submissions never reach here; see submitYoloAnswer.)
            let box = LeitnerScheduler.nextBox(after: assessment, currentBox: currentBox)
            boxes[question.stableID] = box
            let attempt = FlashcardAttemptRecord(
                stableID: question.stableID,
                testVersion: question.testVersion,
                assessment: assessment,
                answerText: currentAnswer,
                boxLevel: box
            )
            attempts.append(attempt)
            currentIndex += 1
            isRevealed = false
            currentAnswer = nil
            return attempt
        }
    }

    /// Yolo mode (S4 with D2/D3/D5): record the current answer, auto-grade it against
    /// the accepted variants and advance regardless of the result — no reveal, no
    /// self-assessment, no second chance. A miss resets the Leitner box to 1.
    @discardableResult
    public mutating func submitYoloAnswer(
        effective: QuestionContent? = nil
    ) -> FlashcardAttemptRecord? {
        guard !isComplete, !isRevealed, let question = currentQuestion else { return nil }
        // Grade against the effective question (resolved official answer or manual
        // override), matching the mock-test yolo path and the flashcard reveal.
        let target = effective ?? question
        let isCorrect = AnswerEvaluator.evaluate(currentAnswer ?? "", against: target)
        if isCorrect {
            return assess(.gotIt)
        }
        let attempt = FlashcardAttemptRecord(
            stableID: question.stableID,
            testVersion: question.testVersion,
            assessment: .again,
            answerText: currentAnswer,
            boxLevel: 1
        )
        attempts.append(attempt)
        boxes[question.stableID] = 1
        currentIndex += 1
        isRevealed = false
        currentAnswer = nil
        return attempt
    }
}