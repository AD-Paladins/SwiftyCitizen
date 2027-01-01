import Foundation

public enum AnswerCardinality: Codable, Hashable {
    case exactly(Int)
}

public struct QuestionContent: Codable, Hashable, Identifiable {
    public let stableID: String
    public let testVersion: USCISTestVersion
    public let officialQuestion: String
    public let acceptedAnswerVariants: [String]
    public let answerCardinality: AnswerCardinality
    public let topic: String
    public let sourceURL: URL?
    public let sourceRevision: String
    public let verificationDate: Date?
    public let isJurisdictionDependent: Bool
    public let isSixtyFiveTwentyQuestion: Bool
    // Optional study aids (Phase 3). Optional + backward-compatible: banks without these
    // keys decode to nil. Curated human content only — never AI-generated.
    // `explanation` is a single English-canonical study aid; TTS hardcodes en-US and every
    // call site relies on that default.
    // No `= nil` default on the stored property: a defaulted `let` in a Codable type is never
    // populated from JSON, so decoding would always yield nil. The nil default lives on the
    // initializer parameter below instead, which keeps existing 11-arg call sites compiling
    // while still decoding present keys.
    public let explanation: String?
    // Grader-only colloquial answer forms (owner T2 hybrid, parity with the web
    // core): never displayed. Optional + backward-compatible like `explanation`.
    public let responseAliases: [String]?

    public init(
        stableID: String,
        testVersion: USCISTestVersion,
        officialQuestion: String,
        acceptedAnswerVariants: [String],
        answerCardinality: AnswerCardinality,
        topic: String,
        sourceURL: URL?,
        sourceRevision: String,
        verificationDate: Date?,
        isJurisdictionDependent: Bool,
        isSixtyFiveTwentyQuestion: Bool,
        explanation: String? = nil,
        responseAliases: [String]? = nil
    ) {
        self.stableID = stableID
        self.testVersion = testVersion
        self.officialQuestion = officialQuestion
        self.acceptedAnswerVariants = acceptedAnswerVariants
        self.answerCardinality = answerCardinality
        self.topic = topic
        self.sourceURL = sourceURL
        self.sourceRevision = sourceRevision
        self.verificationDate = verificationDate
        self.isJurisdictionDependent = isJurisdictionDependent
        self.isSixtyFiveTwentyQuestion = isSixtyFiveTwentyQuestion
        self.explanation = explanation
        self.responseAliases = responseAliases
    }

    public var id: String { stableID }
}

public enum QuestionContentValidationField: String, Equatable {
    case sourceURL
    case sourceRevision
    case verificationDate
}

public enum QuestionContentValidationError: Equatable {
    case emptyID(index: Int)
    case emptyQuestionText(id: String)
    case emptyTopic(id: String)
    case emptyAcceptedAnswers(id: String)
    case duplicateID(id: String)
    case invalidAnswerCardinality(id: String)
    case invalidQuestionCount(expected: Int, actual: Int)
    case missingSourceMetadata(id: String, field: QuestionContentValidationField)
    case questionAssignedToWrongBank(
        id: String, expected: USCISTestVersion, actual: USCISTestVersion)
}

public struct QuestionContentValidationFailure: Error, Equatable {
    public let errors: [QuestionContentValidationError]
}

public struct QuestionContentValidator {
    public static func validate(
        _ questions: [QuestionContent],
        for configuration: TestConfiguration
    ) -> Result<Void, QuestionContentValidationFailure> {
        var errors: [QuestionContentValidationError] = []
        var seenIDs = Set<String>()

        if questions.count != configuration.questionBankCount {
            errors.append(
                .invalidQuestionCount(
                    expected: configuration.questionBankCount,
                    actual: questions.count
                ))
        }

        for (index, question) in questions.enumerated() {
            let id = question.stableID.trimmingCharacters(in: .whitespacesAndNewlines)
            let text = question.officialQuestion.trimmingCharacters(in: .whitespacesAndNewlines)
            let topic = question.topic.trimmingCharacters(in: .whitespacesAndNewlines)

            if id.isEmpty {
                errors.append(.emptyID(index: index))
            } else if !seenIDs.insert(id).inserted {
                errors.append(.duplicateID(id: id))
            }

            if text.isEmpty {
                errors.append(.emptyQuestionText(id: id))
            }

            if topic.isEmpty {
                errors.append(.emptyTopic(id: id))
            }

            if question.acceptedAnswerVariants.isEmpty
                || question.acceptedAnswerVariants.contains(where: {
                    $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                })
            {
                errors.append(.emptyAcceptedAnswers(id: id))
            }

            switch question.answerCardinality {
            case .exactly(let count)
            where count > 0 && count <= question.acceptedAnswerVariants.count:
                break
            default:
                errors.append(.invalidAnswerCardinality(id: id))
            }

            if question.sourceURL?.scheme == nil || question.sourceURL?.host == nil {
                errors.append(.missingSourceMetadata(id: id, field: .sourceURL))
            }

            if question.sourceRevision.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                errors.append(.missingSourceMetadata(id: id, field: .sourceRevision))
            }

            if question.verificationDate == nil {
                errors.append(.missingSourceMetadata(id: id, field: .verificationDate))
            }

            if question.testVersion != configuration.version {
                errors.append(
                    .questionAssignedToWrongBank(
                        id: id,
                        expected: configuration.version,
                        actual: question.testVersion
                    ))
            }
        }

        if errors.isEmpty {
            return .success(())
        }
        return .failure(QuestionContentValidationFailure(errors: errors))
    }
}

extension QuestionContent {
    /// Returns a copy of this question with `acceptedAnswerVariants` replaced, leaving every
    /// other field unchanged. Used to build the effective question when dynamic official
    /// answers (downloaded data or a manual override) resolve a placeholder variant.
    public func withAcceptedAnswerVariants(_ variants: [String]) -> QuestionContent {
        QuestionContent(
            stableID: stableID,
            testVersion: testVersion,
            officialQuestion: officialQuestion,
            acceptedAnswerVariants: variants,
            answerCardinality: answerCardinality,
            topic: topic,
            sourceURL: sourceURL,
            sourceRevision: sourceRevision,
            verificationDate: verificationDate,
            isJurisdictionDependent: isJurisdictionDependent,
            isSixtyFiveTwentyQuestion: isSixtyFiveTwentyQuestion,
            explanation: explanation
        )
    }

    /// Returns a copy of this question with `explanation` replaced, leaving every other
    /// field unchanged. Used to populate explanations from an external dataset after load.
    public func withExplanation(_ explanation: String?) -> QuestionContent {
        QuestionContent(
            stableID: stableID,
            testVersion: testVersion,
            officialQuestion: officialQuestion,
            acceptedAnswerVariants: acceptedAnswerVariants,
            answerCardinality: answerCardinality,
            topic: topic,
            sourceURL: sourceURL,
            sourceRevision: sourceRevision,
            verificationDate: verificationDate,
            isJurisdictionDependent: isJurisdictionDependent,
            isSixtyFiveTwentyQuestion: isSixtyFiveTwentyQuestion,
            explanation: explanation
        )
    }

    public enum AnswerInputMode {
        case selection
        case text
    }

    public var answerInputMode: AnswerInputMode {
        guard acceptedAnswerVariants.count >= 2 else {
            return .text
        }
        let hasVariableAnswer = acceptedAnswerVariants.contains { variant in
            let lower = variant.lowercased()
            return lower.contains("answers will vary") || lower.contains("testupdates")
        }
        return hasVariableAnswer ? .text : .selection
    }

    private static let distractorPoolMax = 4

    public static func distractorOptions(
        for question: QuestionContent,
        from bank: [QuestionContent]
    ) -> [String] {
        let ownVariants = Set(question.acceptedAnswerVariants)
        var candidates: [String] = []
        for other in bank where other.topic == question.topic && other.stableID != question.stableID
        {
            for variant in other.acceptedAnswerVariants {
                if variant.isEmpty || ownVariants.contains(variant) { continue }
                let lower = variant.lowercased()
                if lower.contains("answers will vary") || lower.contains("testupdates") { continue }
                candidates.append(variant)
            }
        }
        let unique = Array(Set(candidates))
        return Array(unique.sorted().prefix(distractorPoolMax))
    }

    public static func shuffleSeed(for stableID: String) -> UInt64 {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in stableID.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x85eb_ca67_87bc_b64c
        }
        return hash
    }
}

public struct SeededShuffle: RandomNumberGenerator {
    public var state: UInt64

    public init(seed: UInt64) {
        self.state = seed == 0 ? 0x9e37_79b9_7f4a_7c15 : seed
    }

    public mutating func next() -> UInt64 {
        state ^= state >> 12
        state ^= state << 25
        state ^= state >> 26
        return state
    }
}
