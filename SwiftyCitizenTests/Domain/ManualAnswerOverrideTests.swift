//
//  ManualAnswerOverrideTests.swift
//  SwiftyCitizenTests
//
//  T3 manual override (spec S2/S6): the overwrite/skip conflict rule and the SwiftData
//  store keyed by (stableID, testVersion).

import Foundation
import SwiftData
import SwiftyCitizenCore
import SwiftyCitizenNetworking
import Testing

@testable import SwiftyCitizen

struct ManualAnswerOverrideTests {

    // MARK: - Conflict rule (S6): prompt only when the downloaded value differs from the
    // stored override and the user has not already chosen "keep mine" for that exact value.

    @Test func promptsWhenDownloadedDiffersFromOverride() {
        #expect(
            ManualAnswerOverridePolicy.needsPrompt(
                overrideText: "My Governor",
                keptDownloadedText: nil,
                downloadedText: "Downloaded Governor"
            )
        )
    }

    @Test func doesNotPromptWhenDownloadedMatchesOverride() {
        #expect(
            !ManualAnswerOverridePolicy.needsPrompt(
                overrideText: "Same Name",
                keptDownloadedText: nil,
                downloadedText: "Same Name"
            )
        )
    }

    @Test func doesNotRepromptForAValueAlreadyKept() {
        #expect(
            !ManualAnswerOverridePolicy.needsPrompt(
                overrideText: "My Governor",
                keptDownloadedText: "Downloaded Governor",
                downloadedText: "Downloaded Governor"
            )
        )
    }

    @Test func doesNotPromptWithoutDownloadedValue() {
        #expect(
            !ManualAnswerOverridePolicy.needsPrompt(
                overrideText: "My Governor",
                keptDownloadedText: nil,
                downloadedText: nil
            )
        )
    }

    @Test func promptsAgainWhenDownloadedValueChangesAfterKeep() {
        #expect(
            ManualAnswerOverridePolicy.needsPrompt(
                overrideText: "My Governor",
                keptDownloadedText: "Old Downloaded",
                downloadedText: "New Downloaded"
            )
        )
    }

    @Test func overwriteAdoptsTheDownloadedValueAndEndsTheConflict() {
        let resolved = ManualAnswerOverridePolicy.resolve(
            overrideText: "My Governor",
            keptDownloadedText: "Old Downloaded",
            downloadedText: "New Downloaded",
            choice: .overwrite
        )
        #expect(resolved.answerText == "New Downloaded")
        #expect(resolved.keptDownloadedText == nil)
        // After overwriting, the stored text equals the downloaded value: no further prompt.
        #expect(
            !ManualAnswerOverridePolicy.needsPrompt(
                overrideText: resolved.answerText,
                keptDownloadedText: resolved.keptDownloadedText,
                downloadedText: "New Downloaded"
            )
        )
    }

    @Test func keepMineRecordsTheAcknowledgedValue() {
        let resolved = ManualAnswerOverridePolicy.resolve(
            overrideText: "My Governor",
            keptDownloadedText: nil,
            downloadedText: "Downloaded Governor",
            choice: .keepMine
        )
        #expect(resolved.answerText == "My Governor")
        #expect(resolved.keptDownloadedText == "Downloaded Governor")
    }

    // MARK: - SwiftData store

    private func makeContainer() throws -> ModelContainer {
        let schema = Schema([ManualAnswerOverride.self])
        let configuration = ModelConfiguration(
            "ManualAnswerOverrideTest",
            schema: schema,
            isStoredInMemoryOnly: true
        )
        return try ModelContainer(for: schema, configurations: [configuration])
    }

    @Test func mapIsDeterministicForLegacyDuplicateRows() throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        // Legacy duplicates that upsert now prevents: insert them raw.
        for text in ["Zeta", "Alpha", "Beta"] {
            context.insert(
                ManualAnswerOverride(
                    questionStableID: "2008-043",
                    testVersion: .twoThousandEight,
                    answerText: text
                ))
        }
        try context.save()
        let rows = try context.fetch(FetchDescriptor<ManualAnswerOverride>())
        #expect(rows.count == 3)
        // The lexicographically last answerText wins, regardless of fetch order.
        #expect(ManualAnswerOverrideStore.map(from: rows)["2008-043|2008"] == "Zeta")
    }

    // MARK: - Conflict presentation deferral (JD-A-006)

    @Test func conflictDeferralPresentsFirstPendingWhenNothingDismissed() {
        #expect(
            OfficialAnswersConflictDeferral.nextPresentable(
                pendingIDs: ["a", "b"],
                dismissedIDs: []
            ) == "a"
        )
    }

    @Test func conflictDeferralSkipsDismissedAndSurfacesNext() {
        #expect(
            OfficialAnswersConflictDeferral.nextPresentable(
                pendingIDs: ["a", "b"],
                dismissedIDs: ["a"]
            ) == "b"
        )
    }

    @Test func conflictDeferralReturnsNilWhenAllDismissed() {
        #expect(
            OfficialAnswersConflictDeferral.nextPresentable(
                pendingIDs: ["a", "b"],
                dismissedIDs: ["a", "b"]
            ) == nil
        )
    }

    @Test func saveEditRemovesExistingRowWhenTextMatchesDownload() throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        try ManualAnswerOverrideStore.upsert(
            in: context,
            stableID: "2008-043",
            testVersion: .twoThousandEight,
            answerText: "Old Answer"
        )
        try ManualAnswerOverrideStore.saveEdit(
            in: context,
            stableID: "2008-043",
            testVersion: .twoThousandEight,
            answerText: "Downloaded Answer",
            downloadedText: "Downloaded Answer"
        )
        try context.save()
        let stored = try context.fetch(FetchDescriptor<ManualAnswerOverride>())
        #expect(stored.isEmpty)
    }

    @Test func saveEditStoresWhenTextDiffersFromDownload() throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        try ManualAnswerOverrideStore.saveEdit(
            in: context,
            stableID: "2008-043",
            testVersion: .twoThousandEight,
            answerText: "My Answer",
            downloadedText: "Downloaded Answer"
        )
        try context.save()
        let stored = try context.fetch(FetchDescriptor<ManualAnswerOverride>())
        #expect(stored.count == 1)
        #expect(stored.first?.answerText == "My Answer")
    }

    @Test func saveEditStoresWhenThereIsNoDownload() throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        try ManualAnswerOverrideStore.saveEdit(
            in: context,
            stableID: "2008-043",
            testVersion: .twoThousandEight,
            answerText: "My Answer",
            downloadedText: nil
        )
        try context.save()
        let stored = try context.fetch(FetchDescriptor<ManualAnswerOverride>())
        #expect(stored.count == 1)
    }

    @Test func deleteRemovesTheExistingOverride() throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        try ManualAnswerOverrideStore.upsert(
            in: context,
            stableID: "2008-043",
            testVersion: .twoThousandEight,
            answerText: "My Answer"
        )
        try context.save()

        try ManualAnswerOverrideStore.delete(
            in: context,
            stableID: "2008-043",
            testVersion: .twoThousandEight
        )
        try context.save()

        let stored = try context.fetch(FetchDescriptor<ManualAnswerOverride>())
        #expect(stored.isEmpty)
        #expect(ManualAnswerOverrideStore.snapshots(in: context)["2008-043|2008"] == nil)
    }

    @Test func deleteMissingKeyIsANoOp() throws {
        let container = try makeContainer()
        let context = ModelContext(container)

        try ManualAnswerOverrideStore.delete(
            in: context,
            stableID: "2008-043",
            testVersion: .twoThousandEight
        )
        try context.save()

        let stored = try context.fetch(FetchDescriptor<ManualAnswerOverride>())
        #expect(stored.isEmpty)
    }

    @Test func deleteOnlyRemovesTheMatchingTestVersion() throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        try ManualAnswerOverrideStore.upsert(
            in: context,
            stableID: "2008-043",
            testVersion: .twoThousandEight,
            answerText: "2008 Answer"
        )
        try ManualAnswerOverrideStore.upsert(
            in: context,
            stableID: "2008-043",
            testVersion: .twoThousandTwentyFive,
            answerText: "2025 Answer"
        )
        try context.save()

        try ManualAnswerOverrideStore.delete(
            in: context,
            stableID: "2008-043",
            testVersion: .twoThousandEight
        )
        try context.save()

        let stored = try context.fetch(FetchDescriptor<ManualAnswerOverride>())
        #expect(stored.count == 1)
        #expect(stored.first?.testVersionRawValue == "2025")
        #expect(stored.first?.answerText == "2025 Answer")
    }

    @Test func overrideRoundTripsThroughTheStore() throws {
        let container = try makeContainer()
        let context = ModelContext(container)

        try ManualAnswerOverrideStore.upsert(
            in: context,
            stableID: "2025-061",
            testVersion: .twoThousandTwentyFive,
            answerText: "My Own Governor"
        )
        try context.save()

        let stored = try context.fetch(FetchDescriptor<ManualAnswerOverride>())
        #expect(stored.count == 1)
        #expect(stored.first?.questionStableID == "2025-061")
        #expect(stored.first?.testVersionRawValue == "2025")
        #expect(stored.first?.answerText == "My Own Governor")
        #expect(stored.first?.keptDownloadedText == nil)
    }

    @Test func upsertReplacesTheExistingRowForKeyInsteadOfDuplicating() throws {
        let container = try makeContainer()
        let context = ModelContext(container)

        try ManualAnswerOverrideStore.upsert(
            in: context, stableID: "2008-043", testVersion: .twoThousandEight, answerText: "First"
        )
        try ManualAnswerOverrideStore.upsert(
            in: context, stableID: "2008-043", testVersion: .twoThousandEight, answerText: "Second"
        )
        // A different version of the same question is a different key: separate row.
        try ManualAnswerOverrideStore.upsert(
            in: context, stableID: "2008-043", testVersion: .sixtyFiveTwenty, answerText: "Third"
        )
        try context.save()

        let stored = try context.fetch(FetchDescriptor<ManualAnswerOverride>())
        #expect(stored.count == 2)
        let byVersion = Dictionary(
            uniqueKeysWithValues: stored.map { ($0.testVersionRawValue, $0.answerText) })
        #expect(byVersion["2008"] == "Second")
        #expect(byVersion["65/20"] == "Third")
    }

    @Test func snapshotsResolveLegacyDuplicatesDeterministically() throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        // Legacy duplicate rows (pre-fix upsert could create them when the uniqueness fetch
        // failed): snapshots must pick one deterministically instead of unspecified order.
        context.insert(
            ManualAnswerOverride(
                questionStableID: "2025-061", testVersion: .twoThousandTwentyFive,
                answerText: "Zeta"
            ))
        context.insert(
            ManualAnswerOverride(
                questionStableID: "2025-061", testVersion: .twoThousandTwentyFive,
                answerText: "Alpha"
            ))
        try context.save()

        let snapshots = ManualAnswerOverrideStore.snapshots(in: context)
        #expect(snapshots["2025-061|2025"] == "Zeta")
    }

    @Test func snapshotsAreScopedByStableIDAndVersion() throws {
        let container = try makeContainer()
        let context = ModelContext(container)

        try ManualAnswerOverrideStore.upsert(
            in: context, stableID: "2025-061", testVersion: .twoThousandTwentyFive,
            answerText: "My Own"
        )
        try context.save()

        let snapshots = ManualAnswerOverrideStore.snapshots(in: context)
        // Key format matches OfficialAnswerResolver.apply(to:jurisdictionCode:data:overrides:).
        #expect(snapshots["2025-061|2025"] == "My Own")
        #expect(snapshots["2025-061|2008"] == nil)
    }
}
