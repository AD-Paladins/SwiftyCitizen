import SwiftUI
import SwiftyCitizenCore

// Persistent most-missed review window (odd/tasks/mistakes-view.md, issue #96, S1/S2):
// the real destination for the Progress hero's Mistakes button, replacing the
// mistakesComingSoon placeholder. One card per missed question (question text, topic,
// failure rate); the Review button opens TargetedReviewView scoped to that exact card
// via the direct `weakCards` entry, which wins over the PendingNavigation scope
// (TargetedReviewView.swift:22-25, :52-55). Rendering references MockTestReviewRowCard:
// the verdict is conveyed as text, never color alone (S5 convention).

struct MistakesView: View {
    let configuration: OnboardingConfiguration
    let rows: [MistakeRow]

    @Environment(ThemeManager.self) private var themeManager
    @State private var reviewTarget: MistakeRow? = nil
    private var palette: AppPalette { themeManager.palette }

    var body: some View {
        Group {
            if rows.isEmpty {
                emptyState
            } else {
                List {
                    ForEach(rows) { row in
                        MistakeRowCard(row: row) { reviewTarget = row }
                            .listRowSeparator(.hidden)
                            .listRowInsets(EdgeInsets(
                                top: Space.sm.value,
                                leading: Space.lg.value,
                                bottom: 0,
                                trailing: Space.lg.value
                            ))
                            .listRowBackground(Color.clear)
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(palette.canvas.ignoresSafeArea())
        .navigationTitle(String(localized: "progressMistakesTitle"))
        .navigationDestination(item: $reviewTarget) { row in
            TargetedReviewView(configuration: configuration, weakCards: [row.stableID])
        }
    }

    private var emptyState: some View {
        VStack(spacing: Space.lg.value) {
            Image(systemName: "checkmark.seal.fill")
                .font(CivicText.headlineLG.font)
                .foregroundStyle(palette.success)
                .accessibilityHidden(true)
            Text(String(localized: "progressMistakesEmpty"))
                .font(CivicText.headlineSM.font)
                .foregroundStyle(palette.ink)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(Space.lg.value)
    }
}

/// One missed-question card. Mirrors MockTestReviewRowCard's structure (question text,
/// a tinted mark row, card style) but the mark conveys the failure count + rate as text.
struct MistakeRowCard: View {
    let row: MistakeRow
    let onReview: () -> Void

    @Environment(ThemeManager.self) private var themeManager
    private var palette: AppPalette { themeManager.palette }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(row.questionText)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(palette.ink)
                .frame(maxWidth: .infinity, alignment: .leading)

            mark

            if !row.topic.isEmpty {
                Text(row.topic)
                    .font(.caption)
                    .foregroundStyle(palette.dimmed)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            Button(String(localized: "progressMistakesReview"), action: onReview)
                .buttonStyle(.bordered)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .cardStyle()
        .accessibilityElement(children: .combine)
    }

    /// SessionFeedbackIndicator-style mark: icon (hidden from VoiceOver) + text label, so
    /// the failure information is conveyed as text, not color alone (S5).
    private var mark: some View {
        HStack(alignment: .center, spacing: Space.sm.value) {
            Image(systemName: "exclamationmark.circle.fill")
                .font(.headline)
                .foregroundStyle(palette.warning)
                .accessibilityHidden(true)
            Text(failureLabel)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(palette.ink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(palette.warning.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
    }

    /// «Missed N times · X%» — interpolation, matching the codebase's localized-string
    /// convention (ProgressTabView coverage string, :161), not format strings.
    private var failureLabel: String {
        let percent = Int((row.failureRate * 100).rounded())
        return "\(String(localized: "progressMistakesMissedCount")) \(row.mistakeCount) · \(percent)%"
    }
}