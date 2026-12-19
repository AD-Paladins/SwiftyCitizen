//
//  QuestionBankLoaderLookupTests.swift
//  SwiftyCitizenTests
//
//  JD-A-002/B-001: the conflict dialog shows the official question text looked up
//  from the bank by stableID, never the raw identifier.

import Foundation
import SwiftyCitizenCore
import Testing

@testable import SwiftyCitizen

struct QuestionBankLoaderLookupTests {
    @Test func officialQuestionTextResolvesStableIDToQuestionText() {
        let text = QuestionBankLoader.officialQuestionText(
            for: "2008-043",
            version: .twoThousandEight
        )
        #expect(text == "Who is the Governor of your state now?")
    }

    @Test func officialQuestionTextReturnsNilForUnknownID() {
        #expect(
            QuestionBankLoader.officialQuestionText(
                for: "9999-999",
                version: .twoThousandEight
            ) == nil
        )
    }
}
