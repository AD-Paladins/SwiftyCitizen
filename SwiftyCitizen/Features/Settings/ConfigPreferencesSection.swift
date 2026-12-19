import SwiftUI
import SwiftyCitizenCore

struct ConfigPreferencesSection: View {
    let configuration: OnboardingConfiguration

    @Environment(ThemeManager.self) private var themeManager
    private var palette: AppPalette { themeManager.palette }

    private var summaryValue: String {
        let version =
            configuration.selectedTestVersion?.displayName ?? String(localized: "commonNotSet")
        let filing =
            configuration.filingDate?.formatted(date: .abbreviated, time: .omitted)
            ?? String(localized: "commonNotSet")
        var parts = [version, filing]
        // Jurisdiction is additive: nil keeps the previous two-part summary unchanged.
        if let code = configuration.jurisdictionCode,
            let name = USJurisdictions.name(for: code)
        {
            parts.append(name)
        }
        return parts.joined(separator: " · ")
    }

    var body: some View {
        SettingsCard {
            VStack(alignment: .leading, spacing: Space.lg.value) {
                NavigationLink(destination: {
                    TestConfigurationView(configuration: configuration)
                }) {
                    HStack(spacing: Space.md.value) {
                        SettingsKeyValueRow(
                            label: "settingsTestConfiguration",
                            value: LocalizedStringKey(summaryValue))
                        Image(systemName: "chevron.right")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundStyle(palette.dimmed)
                            .accessibilityHidden(true)
                    }
                }
            }
        }
    }
}

#Preview {
    NavigationStack {
        ConfigPreferencesSection(
            configuration: OnboardingConfiguration(
                filingDate: Date(timeIntervalSince1970: 1_700_000_000),
                selectedTestVersion: .twoThousandTwentyFive,
                isSixtyFiveTwentyEligible: false,
                disclaimerAccepted: true,
                shuffleQuestions: false
            )
        )
    }
    .environment(ThemeManager())
}
