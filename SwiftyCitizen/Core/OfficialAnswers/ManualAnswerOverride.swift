import Foundation
import SwiftData
import SwiftyCitizenCore
import SwiftyCitizenNetworking

/// A learner's manually edited official answer for one question (spec S2/S5/T3), keyed by
/// (questionStableID, testVersion). Never part of the shared downloaded JSON.
///
/// `keptDownloadedText` records the downloaded value the user chose to keep their own answer
/// against, so the same downloaded value never prompts twice (spec S6). When the downloaded
/// value changes again, the conflict prompts once more.
@Model
final class ManualAnswerOverride {
    var questionStableID: String
    var testVersionRawValue: String
    var answerText: String
    var keptDownloadedText: String?

    init(questionStableID: String, testVersion: USCISTestVersion, answerText: String) {
        self.questionStableID = questionStableID
        self.testVersionRawValue = testVersion.rawValue
        self.answerText = answerText
    }
}

/// The deterministic conflict rule between a stored manual override and newly downloaded data
/// (spec S6): prompt only when the downloaded value differs from the stored answer and the
/// user has not already chosen "keep mine" for that exact value.
enum ManualAnswerOverridePolicy {
    enum Choice {
        case overwrite
        case keepMine
    }

    struct Resolution {
        let answerText: String
        let keptDownloadedText: String?
    }

    static func needsPrompt(
        overrideText: String,
        keptDownloadedText: String?,
        downloadedText: String?
    ) -> Bool {
        guard let downloaded = downloadedText?.trimmingCharacters(in: .whitespacesAndNewlines),
            !downloaded.isEmpty
        else {
            return false
        }
        let mine = overrideText.trimmingCharacters(in: .whitespacesAndNewlines)
        if mine == downloaded {
            return false
        }
        if keptDownloadedText?.trimmingCharacters(in: .whitespacesAndNewlines) == downloaded {
            return false
        }
        return true
    }

    /// Applies the user's choice. Overwrite adopts the downloaded value (ending the conflict);
    /// keep mine preserves the user's text and acknowledges the downloaded value so it does
    /// not prompt again for the same value.
    static func resolve(
        overrideText: String,
        keptDownloadedText: String?,
        downloadedText: String?,
        choice: Choice
    ) -> Resolution {
        switch choice {
        case .overwrite:
            return Resolution(
                answerText: downloadedText ?? overrideText,
                keptDownloadedText: nil
            )
        case .keepMine:
            return Resolution(
                answerText: overrideText,
                keptDownloadedText: downloadedText
            )
        }
    }
}

/// The cancelled-conflict deferral rule (JD-A-006, tested in isolation): the learner may
/// cancel a conflict prompt; it stays dismissed until the next launch, and cancelling one
/// surfaces the next pending conflict in deterministic order.
enum OfficialAnswersConflictDeferral {
    /// The first pending conflict id the UI may present, skipping dismissed ones.
    static func nextPresentable(pendingIDs: [String], dismissedIDs: Set<String>) -> String? {
        pendingIDs.first { !dismissedIDs.contains($0) }
    }
}

/// Single writer for the override store: every mutation goes through `upsert`, which keeps the
/// (stableID, testVersion) key unique instead of duplicating rows.
enum ManualAnswerOverrideStore {
    /// Throws when the uniqueness fetch fails; callers must skip the write in that case,
    /// because inserting without a successful uniqueness check could duplicate the key
    /// (JD-B-004).
    static func upsert(
        in context: ModelContext,
        stableID: String,
        testVersion: USCISTestVersion,
        answerText: String
    ) throws {
        let rawValue = testVersion.rawValue
        let descriptor = FetchDescriptor<ManualAnswerOverride>(
            predicate: #Predicate {
                $0.questionStableID == stableID && $0.testVersionRawValue == rawValue
            }
        )
        let existing = try context.fetch(descriptor)
        if let row = existing.first {
            row.answerText = answerText
            return
        }
        context.insert(
            ManualAnswerOverride(
                questionStableID: stableID,
                testVersion: testVersion,
                answerText: answerText
            ))
    }

    /// Persists the learner's edit. When the typed text equals the currently downloaded
    /// value, no manual override is stored (JD-A-004): an existing row for the key is
    /// removed so the downloaded answer shows through, otherwise nothing is written.
    /// Throws only when the store fetch/delete fails; callers surface the failure.
    static func saveEdit(
        in context: ModelContext,
        stableID: String,
        testVersion: USCISTestVersion,
        answerText: String,
        downloadedText: String?
    ) throws {
        let rawValue = testVersion.rawValue
        let descriptor = FetchDescriptor<ManualAnswerOverride>(
            predicate: #Predicate {
                $0.questionStableID == stableID && $0.testVersionRawValue == rawValue
            }
        )
        let existing = try context.fetch(descriptor)
        let downloaded = downloadedText?.trimmingCharacters(in: .whitespacesAndNewlines)
        let typed = answerText.trimmingCharacters(in: .whitespacesAndNewlines)
        if let downloaded, !downloaded.isEmpty, typed == downloaded {
            for row in existing {
                context.delete(row)
            }
            return
        }
        if let row = existing.first {
            row.answerText = answerText
            return
        }
        context.insert(
            ManualAnswerOverride(
                questionStableID: stableID,
                testVersion: testVersion,
                answerText: answerText
            ))
    }

    /// Removes the override for (stableID, testVersion) so the downloaded answer (or the
    /// official placeholder) shows through again. Deleting a key that does not exist is a
    /// no-op. Throws only when the uniqueness fetch fails; callers surface the failure.
    static func delete(
        in context: ModelContext,
        stableID: String,
        testVersion: USCISTestVersion
    ) throws {
        let rawValue = testVersion.rawValue
        let descriptor = FetchDescriptor<ManualAnswerOverride>(
            predicate: #Predicate {
                $0.questionStableID == stableID && $0.testVersionRawValue == rawValue
            }
        )
        let existing = try context.fetch(descriptor)
        for row in existing {
            context.delete(row)
        }
    }

    /// Key → text map in the format `OfficialAnswerResolver.apply(to:…overrides:)` expects.
    static func snapshots(in context: ModelContext) -> [String: String] {
        let rows = (try? context.fetch(FetchDescriptor<ManualAnswerOverride>())) ?? []
        return map(from: rows)
    }

    /// Builds the resolver's key → text map for an arbitrary row list. Deterministic
    /// ordering (JD-B-002): when legacy duplicate (stableID, testVersion) rows exist, the
    /// lexicographically last answerText wins, so a view holding a live `@Query` list can
    /// never display or grade a different answer across launches.
    static func map(from rows: [ManualAnswerOverride]) -> [String: String] {
        let ordered = rows.sorted { lhs, rhs in
            (lhs.questionStableID, lhs.testVersionRawValue, lhs.answerText)
                < (rhs.questionStableID, rhs.testVersionRawValue, rhs.answerText)
        }
        var result: [String: String] = [:]
        for row in ordered {
            result[
                OfficialAnswerResolver.overrideKey(
                    stableID: row.questionStableID,
                    testVersionRawValue: row.testVersionRawValue
                )] = row.answerText
        }
        return result
    }
}
