import SwiftUI
import SwiftyCitizenNetworking

/// Settings section surfacing the official-answers sync state (official-answers-visibility,
/// S4): status derived from the service's fetch outcome, the snapshot date, and a manual
/// refresh. Read-only with respect to the fallback chain — it never changes download
/// semantics, it only displays them and triggers the same `refresh()` the launch uses.
struct OfficialAnswersSection: View {
    @Environment(OfficialAnswersService.self) private var officialAnswers
    @Environment(ThemeManager.self) private var themeManager
    private var palette: AppPalette { themeManager.palette }
    @State private var isRefreshing = false

    var body: some View {
        SettingsCard {
            VStack(alignment: .leading, spacing: Space.md.value) {
                HStack(alignment: .firstTextBaseline, spacing: Space.md.value) {
                    Image(systemName: statusIcon)
                        .foregroundStyle(statusColor)
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .accessibilityHidden(true)
                    Text(statusLabel)
                        .font(CivicText.bodyMD.font)
                        .foregroundStyle(palette.ink)
                    Spacer(minLength: Space.sm.value)
                    if isRefreshing {
                        ProgressView()
                            .accessibilityLabel("officialAnswersUpdating")
                    }
                }
                if let lastUpdated = officialAnswers.current?.lastUpdated {
                    HStack(alignment: .firstTextBaseline, spacing: Space.md.value) {
                        Text("officialAnswersLastUpdated")
                            .font(CivicText.bodyMD.font)
                            .foregroundStyle(palette.ink)
                        Spacer(minLength: Space.sm.value)
                        Text(verbatim: lastUpdated.formatted(date: .abbreviated, time: .shortened))
                            .font(CivicText.labelMD.font)
                            .foregroundStyle(palette.dimmed)
                            .multilineTextAlignment(.trailing)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                Button(action: refreshNow) {
                    Text("officialAnswersUpdateNow")
                        .font(CivicText.labelMD.font)
                }
                .buttonStyle(.bordered)
                .disabled(isRefreshing)
            }
        }
    }

    private func refreshNow() {
        isRefreshing = true
        Task {
            await officialAnswers.refresh()
            isRefreshing = false
        }
    }

    private var statusLabel: LocalizedStringKey {
        switch officialAnswers.fetchOutcome {
        case .fresh: "officialAnswersStatusFresh"
        case .cacheOnly: "officialAnswersStatusCacheOnly"
        case .unavailable: "officialAnswersStatusUnavailable"
        case .neverFetched: "officialAnswersStatusChecking"
        }
    }

    private var statusIcon: String {
        switch officialAnswers.fetchOutcome {
        case .fresh: "checkmark.circle.fill"
        case .cacheOnly: "arrow.down.circle.fill"
        case .unavailable: "exclamationmark.triangle.fill"
        case .neverFetched: "arrow.triangle.2.circlepath"
        }
    }

    private var statusColor: Color {
        switch officialAnswers.fetchOutcome {
        case .fresh: palette.success
        case .cacheOnly: palette.warning
        case .unavailable: palette.danger
        case .neverFetched: palette.dimmed
        }
    }
}

#Preview {
    NavigationStack {
        OfficialAnswersSection()
    }
    .environment(ThemeManager())
    .environment(OfficialAnswersService())
}