import SwiftUI
import SwiftyCitizenCore

struct SessionFeedbackIndicator: View {
    let answer: MockTestAnswer

    @Environment(ThemeManager.self) private var themeManager
    private var palette: AppPalette { themeManager.palette }

    var body: some View {
        let feedback = AnswerFeedback.make(answer, palette: palette)
        HStack(alignment: .center, spacing: Space.sm.value) {
            Image(systemName: feedback.image)
                .font(.headline)
                .foregroundStyle(feedback.tint)
                .accessibilityHidden(true)
            Text(feedback.label)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(palette.ink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(feedback.tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
    }
}

struct AcceptedAnswerCard: View {
    let question: QuestionContent

    @Environment(ThemeManager.self) private var themeManager
    private var palette: AppPalette { themeManager.palette }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.sm.value) {
            Text("studyFlashcardOfficialAnswer")
                .font(.caption.weight(.semibold))
                .foregroundStyle(palette.dimmed)

            ForEach(question.acceptedAnswerVariants, id: \.self) { variant in
                HStack(alignment: .top, spacing: Space.sm.value) {
                    Image(systemName: "checkmark")
                        .font(.footnote.bold())
                        .foregroundStyle(palette.success)
                        .accessibilityHidden(true)
                    Text(variant)
                        .font(.body.weight(.medium))
                        .foregroundStyle(palette.ink)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .cardStyle()
    }
}

struct AnswerFeedback {
    let image: String
    let label: String
    let tint: Color

    static func make(_ answer: MockTestAnswer, palette: AppPalette) -> AnswerFeedback {
        if !answer.isCorrect {
            return AnswerFeedback(image: "xmark.circle.fill", label: String(localized: "mocktestResultIncorrectLabel"), tint: palette.danger)
        }
        switch answer.matchType {
        case .complete:
            return AnswerFeedback(image: "checkmark.seal.fill", label: String(localized: "mocktestResultCorrectLabel"), tint: palette.success)
        case .partial:
            return AnswerFeedback(
                image: "exclamationmark.triangle.fill",
                label: String(localized: "studyFlashcardAcceptedNotice"),
                tint: palette.warning
            )
        case .none:
            return AnswerFeedback(image: "xmark.circle.fill", label: String(localized: "mocktestResultIncorrectLabel"), tint: palette.danger)
        }
    }
}

struct PrimaryActionButton: View {
    let title: LocalizedStringKey
    let systemImage: String
    var enabled: Bool = true
    /// Direction 04 (odd/tasks/voice-ui-animations.md T3): once the answer is
    /// committed, a check draws itself next to the title. Default false keeps
    /// every other caller's button byte-identical.
    var showsCommitCheck: Bool = false
    let action: () -> Void

    @Environment(ThemeManager.self) private var themeManager
    private var palette: AppPalette { themeManager.palette }

    var body: some View {
        Button(action: action) {
            if showsCommitCheck {
                HStack(spacing: Space.sm.value) {
                    Image(systemName: systemImage)
                    Text(title)
                    CommitCheckMark()
                }
                .font(.headline)
                .frame(maxWidth: .infinity)
            } else {
                Label(title, systemImage: systemImage)
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
        }
        // Voice feedback patch: a disabled submit button reads as disabled (dimmed fill
        // and no interaction), not as an enabled one.
        .pillButton(background: enabled ? palette.primary : palette.dimmed)
        .disabled(!enabled)
    }
}

/// Direction 04 (T3): the check that draws itself on commit — a stroked path
/// trimmed from nothing to full (the design's `stroke-dashoffset` draw).
/// Reduced motion renders it already drawn (the design's reduced-motion rule).
private struct CommitCheckMark: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drawn = false

    var body: some View {
        CheckPath()
            .trim(from: 0, to: drawn ? 1 : 0)
            .stroke(
                Color.white,
                style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round)
            )
            .frame(width: 16, height: 16)
            .accessibilityHidden(true)
            .onAppear {
                guard !reduceMotion else {
                    drawn = true
                    return
                }
                withAnimation(.easeOut(duration: 0.25).delay(0.1)) {
                    drawn = true
                }
            }
    }
}

/// The check glyph path, scaled from the design's 16x16 viewBox
/// (`M3 8.5 6.5 12 13 4.5`).
private struct CheckPath: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width
        let h = rect.height
        path.move(to: CGPoint(x: w * 3 / 16, y: h * 8.5 / 16))
        path.addLine(to: CGPoint(x: w * 6.5 / 16, y: h * 12 / 16))
        path.addLine(to: CGPoint(x: w * 13 / 16, y: h * 4.5 / 16))
        return path
    }
}

struct EmptyStateView: View {
    let systemImage: String
    let title: LocalizedStringKey
    let message: LocalizedStringKey

    @Environment(ThemeManager.self) private var themeManager
    private var palette: AppPalette { themeManager.palette }

    var body: some View {
        VStack(spacing: Space.sm.value) {
            Image(systemName: systemImage)
                .font(.title2)
                .foregroundStyle(palette.dimmed)
            Text(title)
                .font(CivicText.headlineSM.font)
            Text(message)
                .font(CivicText.bodyMD.font)
                .foregroundStyle(palette.dimmed)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Space.lg.value)
        .padding(.horizontal, 12)
        .cardStyle()
    }
}

struct ConfigurationSummaryView: View {
    let configuration: OnboardingConfiguration

    @Environment(ThemeManager.self) private var themeManager
    private var palette: AppPalette { themeManager.palette }

    var body: some View {
        Group {
            if let testConfiguration = configuration.testConfiguration {
                VStack(alignment: .leading, spacing: Space.sm.value) {
                     HStack {
                         Image(systemName: "checkmark.shield")
                             .foregroundStyle(palette.primary)
                         Text(testVersionTitle)
                             .font(CivicText.headlineSM.font)
                             .foregroundStyle(palette.ink)
                     }
                    HStack(spacing: Space.md.value) {
                        SummaryMetricView(value: "\(testConfiguration.questionBankCount)", label: "configMetricQuestions")
                        SummaryMetricView(value: "\(testConfiguration.maximumQuestionsAsked)", label: "configMetricAsked")
                        SummaryMetricView(value: "\(testConfiguration.passingScore)", label: "configMetricToPass")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .cardStyle()
            }
        }
    }

    private var testVersionTitle: LocalizedStringKey {
        guard let value = configuration.selectedTestVersion?.displayName else {
            return LocalizedStringKey("configTestConfigurationFallback")
        }
        return LocalizedStringKey(value)
    }
 }

struct SummaryMetricView: View {
    let value: String
    let label: LocalizedStringKey
    var tint: Color? = nil

    @Environment(ThemeManager.self) private var themeManager
    private var palette: AppPalette { themeManager.palette }

    var body: some View {
         VStack(alignment: .leading, spacing: Space.xs.value) {
             Text(label)
                 .font(CivicText.labelMD.font)
                 .foregroundStyle(palette.dimmed)
             Text(value)
                 .font(CivicText.headlineLG.font)
                 .foregroundStyle(tint ?? palette.ink)
         }
         .frame(maxWidth: .infinity, alignment: .leading)
         .padding(.horizontal, Space.md.value)
         .padding(.vertical, Space.sm.value)
         .cardStyle()
     }
}

struct StudyEntryCard<Route: Hashable>: View {
    let title: LocalizedStringKey
    let subtitle: LocalizedStringKey
    let systemImage: String
    let actionLabel: LocalizedStringKey
    let iconBackground: Color
    let iconForeground: Color
    let actionTint: Color
    let value: Route
    /// Optional trailing value/badge (e.g. a spaced-repetition "N due" count). Rendered as a
    /// compact pill; callers pass an unstyled `Text` so the card owns the palette styling.
    var badge: Text? = nil

    @Environment(ThemeManager.self) private var themeManager
    private var palette: AppPalette { themeManager.palette }

    var body: some View {
        NavigationLink(value: value) {
            HStack(spacing: Space.lg.value) {
                ZStack {
                    Circle().fill(iconBackground)
                    Image(systemName: systemImage)
                        .font(.system(size: 20, weight: .semibold, design: .rounded))
                        .foregroundStyle(iconForeground)
                }
                .frame(width: 40, height: 40)

                VStack(alignment: .leading, spacing: Space.xs.value) {
                    Text(title)
                        .font(CivicText.headlineSM.font)
                        .foregroundStyle(palette.ink)
                    Text(subtitle)
                        .font(CivicText.bodySM.font)
                        .multilineTextAlignment(.leading)
                        .foregroundStyle(palette.dimmed)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                HStack(spacing: Space.xs.value) {
                    if let badge {
                        badge
                            .font(CivicText.labelSM.font.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(palette.primary)
                            .padding(.horizontal, Space.sm.value)
                            .padding(.vertical, 4)
                            .background(palette.primary.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
                    }
                    Text(actionLabel)
                        .font(CivicText.labelSM.font)
                        .fontWeight(.bold)
                        .foregroundStyle(actionTint)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(palette.dimmed)
                }
            }
            .padding(Space.lg.value)
        }
        .cardStyle()
        .accessibilityLabel(Text("\(title), \(actionLabel)"))
    }
}

struct SelectionTile: View {
    let text: String
    let isSelected: Bool
    let action: () -> Void

    @Environment(ThemeManager.self) private var themeManager
    private var palette: AppPalette { themeManager.palette }

    var body: some View {
        Button(action: action) {
            HStack(spacing: Space.sm.value) {
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.headline)
                        .foregroundStyle(palette.primary)
                }
                Text(text)
                    .font(.body)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.md)
            .background(palette.surface, in: RoundedRectangle(cornerRadius: 12))
        }
        .border(isSelected ? palette.primary : palette.ink.opacity(0.3), width: isSelected ? 2 : 1)
        .accessibilityLabel(isSelected ? "\(text)\(String(localized: "selectionSelected"))" : text)
    }
}
