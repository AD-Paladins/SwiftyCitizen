//
//  OfficialAnswerResolverTests.swift
//  SwiftyCitizenTests
//
//  T2 resolution (spec S3/S5): the 17 stableID→schema-field mappings, the placeholder
//  fallback rule, manual-override precedence, and the nil-jurisdiction regression pin.
//

import Foundation
import SwiftyCitizenCore
import SwiftyCitizenNetworking
import Testing

@testable import SwiftyCitizen

struct OfficialAnswerResolverTests {

    // MARK: - Fixtures

    /// The 17 placeholder entries enumerated from the banks (spec S3).
    private static let senatorIDs = ["2008-020", "2025-023"]
    private static let delegateIDs = ["2008-023", "2025-029"]
    private static let presidentIDs = ["2008-028", "2025-038"]
    private static let vicePresidentIDs = ["2008-029", "2025-039"]
    private static let chiefJusticeIDs = ["2008-040", "2025-057"]
    private static let governorIDs = ["2008-043", "2025-061"]
    private static let capitalIDs = ["2008-044", "2025-062"]
    private static let partyIDs = ["2008-046"]
    private static let speakerIDs = ["2008-047", "2025-030"]

    private static let allMappedIDs: [String] =
        senatorIDs + delegateIDs + presidentIDs + vicePresidentIDs + chiefJusticeIDs
        + governorIDs + capitalIDs + partyIDs + speakerIDs

    private func question(
        _ stableID: String,
        variants: [String],
        version: USCISTestVersion = .twoThousandTwentyFive
    ) -> QuestionContent {
        QuestionContent(
            stableID: stableID,
            testVersion: version,
            officialQuestion: "Question \(stableID)?",
            acceptedAnswerVariants: variants,
            answerCardinality: .exactly(1),
            topic: "System of Government",
            sourceURL: URL(string: "https://www.uscis.gov/i-809d")!,
            sourceRevision: "test-rev",
            verificationDate: Date(timeIntervalSince1970: 0),
            isJurisdictionDependent: true,
            isSixtyFiveTwentyQuestion: false
        )
    }

    private func placeholderBank() -> [QuestionContent] {
        Self.allMappedIDs.map { question($0, variants: ["Answers will vary. [Test placeholder.]"]) }
    }

    private func resolvedByID(_ resolved: [QuestionContent]) -> [String: QuestionContent] {
        Dictionary(uniqueKeysWithValues: resolved.map { ($0.stableID, $0) })
    }

    // MARK: - Mapping coverage

    @Test func mapsAllSeventeenStableIDsToSchemaFields() {
        let data = OfficialAnswersFixtures.sample()
        let resolved = resolvedByID(
            OfficialAnswerResolver.apply(
                to: placeholderBank(),
                jurisdictionCode: "CA",
                data: data
            )
        )
        #expect(Self.allMappedIDs.count == 17)

        let senators = ["Alex Test senator", "Kami Test senator"]
        for id in Self.senatorIDs {
            #expect(resolved[id]?.acceptedAnswerVariants == senators)
        }
        for id in Self.delegateIDs {
            #expect(resolved[id]?.acceptedAnswerVariants == ["Adam Delegate"])
        }
        for id in Self.presidentIDs {
            #expect(resolved[id]?.acceptedAnswerVariants == ["Jane Citizen"])
        }
        for id in Self.vicePresidentIDs {
            #expect(resolved[id]?.acceptedAnswerVariants == ["John Doe"])
        }
        for id in Self.chiefJusticeIDs {
            #expect(resolved[id]?.acceptedAnswerVariants == ["Earl Chief"])
        }
        for id in Self.governorIDs {
            #expect(resolved[id]?.acceptedAnswerVariants == ["Gavin Testson"])
        }
        for id in Self.capitalIDs {
            #expect(resolved[id]?.acceptedAnswerVariants == ["Sacramento"])
        }
        for id in Self.partyIDs {
            #expect(resolved[id]?.acceptedAnswerVariants == ["Test Party"])
        }
        for id in Self.speakerIDs {
            #expect(resolved[id]?.acceptedAnswerVariants == ["Nancy Speaker"])
        }
    }

    @Test func resolutionKeepsOfficialQuestionTextAndMetadata() {
        let data = OfficialAnswersFixtures.sample()
        let bank = placeholderBank()
        let resolved = OfficialAnswerResolver.apply(to: bank, jurisdictionCode: "CA", data: data)

        for (original, effective) in zip(bank, resolved) {
            #expect(effective.stableID == original.stableID)
            #expect(effective.officialQuestion == original.officialQuestion)
            #expect(effective.topic == original.topic)
            #expect(effective.answerCardinality == original.answerCardinality)
            #expect(effective.testVersion == original.testVersion)
            #expect(effective.sourceURL == original.sourceURL)
            #expect(effective.sourceRevision == original.sourceRevision)
            #expect(effective.verificationDate == original.verificationDate)
            #expect(effective.isJurisdictionDependent == original.isJurisdictionDependent)
        }
    }

    // MARK: - Fallback rule

    @Test func keepsBankUnchangedWithoutJurisdiction() {
        let bank = placeholderBank()
        let resolved = OfficialAnswerResolver.apply(
            to: bank,
            jurisdictionCode: nil,
            data: OfficialAnswersFixtures.sample()
        )
        #expect(resolved == bank)
    }

    @Test func keepsBankUnchangedWithoutData() {
        let bank = placeholderBank()
        let resolved = OfficialAnswerResolver.apply(
            to: bank,
            jurisdictionCode: "CA",
            data: nil
        )
        #expect(resolved == bank)
    }

    @Test func keepsBankUnchangedForUnknownJurisdictionCode() {
        let bank = placeholderBank()
        let resolved = OfficialAnswerResolver.apply(
            to: bank,
            jurisdictionCode: "ZZ",
            data: OfficialAnswersFixtures.sample()
        )
        #expect(resolved == bank)
    }

    @Test func keepsPlaceholderWhenJurisdictionFieldsAreEmpty() {
        // DC fixture: empty governor/capital/senators and null delegate stay unresolvable,
        // so those questions keep their original placeholder text.
        let bank = [
            question("2025-061", variants: ["Answers will vary. [Governor placeholder.]"]),
            question("2025-062", variants: ["Answers will vary. [Capital placeholder.]"]),
            question("2025-023", variants: ["Answers will vary. [Senator placeholder.]"]),
            question("2025-029", variants: ["Answers will vary. [Delegate placeholder.]"]),
            question(
                "2025-038", variants: ["Visit uscis.gov/citizenship/testupdates for the President."]
            ),
        ]
        let resolved = resolvedByID(
            OfficialAnswerResolver.apply(
                to: bank, jurisdictionCode: "DC", data: OfficialAnswersFixtures.sample())
        )
        #expect(
            resolved["2025-061"]?.acceptedAnswerVariants == [
                "Answers will vary. [Governor placeholder.]"
            ])
        #expect(
            resolved["2025-062"]?.acceptedAnswerVariants == [
                "Answers will vary. [Capital placeholder.]"
            ])
        #expect(
            resolved["2025-023"]?.acceptedAnswerVariants == [
                "Answers will vary. [Senator placeholder.]"
            ])
        #expect(
            resolved["2025-029"]?.acceptedAnswerVariants == [
                "Answers will vary. [Delegate placeholder.]"
            ])
        // National fields resolve for every jurisdiction.
        #expect(resolved["2025-038"]?.acceptedAnswerVariants == ["Jane Citizen"])
    }

    @Test func neverOverwritesNonPlaceholderContent() {
        let data = OfficialAnswersFixtures.sample()
        let bank = [
            // A real-answer question sharing a mapped stableID must not be touched.
            question("2025-061", variants: ["Real Governor Name"]),
            // A non-mapped question is untouched.
            question("2025-001", variants: ["The Constitution"]),
        ]
        let resolved = OfficialAnswerResolver.apply(to: bank, jurisdictionCode: "CA", data: data)
        #expect(resolved == bank)
    }

    // MARK: - Manual override precedence

    @Test func manualOverrideReplacesVariantsWithoutJurisdictionOrData() {
        let bank = [question("2025-061", variants: ["Answers will vary. [Governor placeholder.]"])]
        let resolved = OfficialAnswerResolver.apply(
            to: bank,
            jurisdictionCode: nil,
            data: nil,
            overrides: ["2025-061|2025": "My Own Governor"]
        )
        #expect(resolved.first?.acceptedAnswerVariants == ["My Own Governor"])
    }

    @Test func manualOverrideWinsOverDownloadedData() {
        let bank = [question("2025-061", variants: ["Answers will vary. [Governor placeholder.]"])]
        let resolved = OfficialAnswerResolver.apply(
            to: bank,
            jurisdictionCode: "CA",
            data: OfficialAnswersFixtures.sample(),
            overrides: ["2025-061|2025": "My Own Governor"]
        )
        #expect(resolved.first?.acceptedAnswerVariants == ["My Own Governor"])
    }

    @Test func overrideIsScopedToItsTestVersion() {
        let bank = [question("2025-061", variants: ["Answers will vary. [Governor placeholder.]"])]
        let resolved = OfficialAnswerResolver.apply(
            to: bank,
            jurisdictionCode: nil,
            data: nil,
            overrides: ["2025-061|2008": "Wrong Version Override"]
        )
        #expect(
            resolved.first?.acceptedAnswerVariants == ["Answers will vary. [Governor placeholder.]"]
        )
    }

    @Test func staleOverrideDoesNotShadowRealBankAnswer() {
        // JD-A-004: once the bank publishes a real answer, a stale manual override must not
        // shadow it — real bank content always wins.
        let bank = [question("2025-061", variants: ["Real Governor Name"])]
        let resolved = OfficialAnswerResolver.apply(
            to: bank,
            jurisdictionCode: nil,
            data: nil,
            overrides: ["2025-061|2025": "Stale Override"]
        )
        #expect(resolved.first?.acceptedAnswerVariants == ["Real Governor Name"])
    }

    @Test func blankOverrideIsIgnored() {
        let bank = [question("2025-061", variants: ["Answers will vary. [Governor placeholder.]"])]
        let resolved = OfficialAnswerResolver.apply(
            to: bank,
            jurisdictionCode: nil,
            data: nil,
            overrides: ["2025-061|2025": "   "]
        )
        #expect(
            resolved.first?.acceptedAnswerVariants == ["Answers will vary. [Governor placeholder.]"]
        )
    }

    // MARK: - Downloaded value lookup (used by the override-conflict prompt)

    @Test func downloadedVariantsExposeTheDownloadedValueForAStableID() {
        let data = OfficialAnswersFixtures.sample()
        #expect(
            OfficialAnswerResolver.downloadedVariants(
                for: "2025-061",
                testVersion: .twoThousandTwentyFive,
                jurisdictionCode: "CA",
                data: data
            ) == ["Gavin Testson"]
        )
        #expect(
            OfficialAnswerResolver.downloadedVariants(
                for: "2025-061",
                testVersion: .twoThousandTwentyFive,
                jurisdictionCode: nil,
                data: data
            ) == nil
        )
        #expect(
            OfficialAnswerResolver.downloadedVariants(
                for: "2008-039",  // "How many justices" has no schema-v1 field
                testVersion: .twoThousandEight,
                jurisdictionCode: "CA",
                data: data
            ) == nil
        )
    }

    // MARK: - Evaluation chain (MockTestState receives the effective content)

    @Test func mockTestEvaluatesAgainstTheEffectiveQuestion() {
        let raw = question("2025-061", variants: ["Answers will vary. [Governor placeholder.]"])
        let effective = raw.withAcceptedAnswerVariants(["Gavin Testson"])
        var state = MockTestState(questions: [raw], maximumQuestionsAsked: 1, passingScore: 1)

        let answer = state.record("Gavin Testson", evaluating: effective)

        #expect(answer?.questionStableID == "2025-061")
        #expect(answer?.isCorrect == true)
        #expect(answer?.matchType == .complete)
    }

    @Test func mockTestWithoutEffectiveQuestionKeepsPlaceholderEvaluation() {
        let raw = question("2025-061", variants: ["Answers will vary. [Governor placeholder.]"])
        var state = MockTestState(questions: [raw], maximumQuestionsAsked: 1, passingScore: 1)

        let answer = state.record("Gavin Testson")

        #expect(answer?.isCorrect == false)
    }

    @Test func mockTestEvaluatesOverrideTextAsTheAcceptedAnswer() {
        let raw = question("2025-061", variants: ["Answers will vary. [Governor placeholder.]"])
        let overridden = raw.withAcceptedAnswerVariants(["My Own Governor"])
        var state = MockTestState(questions: [raw], maximumQuestionsAsked: 1, passingScore: 1)

        let answer = state.record("My Own Governor", evaluating: overridden)

        #expect(answer?.isCorrect == true)
    }

    // MARK: - Regression pin: nil jurisdiction keeps today's placeholder behavior exactly

    @Test func nilJurisdictionProducesExactlyTheCurrentPlaceholderBehavior() {
        let bank = placeholderBank()
        let data = OfficialAnswersFixtures.sample()

        let resolved = OfficialAnswerResolver.apply(
            to: bank,
            jurisdictionCode: nil,
            data: data,
            overrides: [:]
        )

        // Byte-identical bank: placeholder text, ordering, and every field preserved.
        #expect(resolved == bank)
        for question in resolved {
            #expect(
                question.acceptedAnswerVariants.allSatisfy { variant in
                    let lower = variant.lowercased()
                    return lower.contains("answers will vary") || lower.contains("testupdates")
                })
            if case .selection = question.answerInputMode {
                Issue.record("expected text input mode")
            }
        }
    }
}
