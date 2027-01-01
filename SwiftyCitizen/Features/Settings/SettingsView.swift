import SwiftUI
import SwiftData
import SwiftyCitizenCore
import SwiftyCitizenNetworking

struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(ThemeManager.self) private var themeManager
    private var palette: AppPalette { themeManager.palette }
    @Query private var savedConfigurations: [SavedOnboardingConfiguration]
    
    let configuration: OnboardingConfiguration
    
    @State private var showResetConfirmation = false
    /// S4/D3: opt-in yolo session mode (flashcards + mock test).
    @AppStorage("yoloSessionModeEnabled") private var yoloEnabled = false
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.sm.value) {
                SettingsSectionTitle(icon: "graduationcap", title: "settingsStudyExamPreferences")
                ConfigPreferencesSection(configuration: configuration)
                    .padding(.bottom, Space.lg.value)
                SettingsSectionTitle(icon: "questionmark.circle", title: "settingsStudySetHeader")
                StudySetSummarySection(configuration: configuration)
                    .padding(.bottom, Space.lg.value)
                SettingsSectionTitle(icon: "paintpalette", title: "settingsAppearance")
                AppearanceSection()
                    .padding(.bottom, Space.lg.value)
                SettingsSectionTitle(icon: "waveform", title: "settingsSessionModes")
                SettingsCard {
                    // S4/D3: yolo is opt-in; default off keeps the continue-button flow.
                    Toggle(isOn: $yoloEnabled) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("yoloSessionModeTitle")
                                .font(CivicText.bodyMD.font)
                                .foregroundStyle(palette.ink)
                            Text("yoloSessionModeSubtitle")
                                .font(CivicText.bodySM.font)
                                .foregroundStyle(palette.dimmed)
                        }
                    }
                    .tint(palette.primary)
                }
                .padding(.bottom, Space.lg.value)
                SettingsSectionTitle(icon: "info.circle", title: "contentInfoTitle")
                SettingsCard {
                    NavigationLink {
                        ContentInformationView(configuration: configuration)
                    } label: {
                        HStack(spacing: Space.md.value) {
                            Text("contentInfoEntryTitle")
                                .font(CivicText.bodyMD.font)
                                .foregroundStyle(palette.ink)
                            Spacer(minLength: Space.sm.value)
                            Image(systemName: "chevron.right")
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                                .foregroundStyle(palette.dimmed)
                                .accessibilityHidden(true)
                        }
                    }
                }
                .padding(.bottom, Space.lg.value)
                SettingsSectionTitle(icon: "books.vertical", title: "questionReaderTitle")
                SettingsCard {
                    NavigationLink {
                        QuestionReaderView(configuration: configuration)
                    } label: {
                        HStack(spacing: Space.md.value) {
                            Text("questionReaderEntryTitle")
                                .font(CivicText.bodyMD.font)
                                .foregroundStyle(palette.ink)
                            Spacer(minLength: Space.sm.value)
                            Image(systemName: "chevron.right")
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                                .foregroundStyle(palette.dimmed)
                                .accessibilityHidden(true)
                        }
                    }
                }
                .padding(.bottom, Space.lg.value)
                SettingsSectionTitle(icon: "newspaper", title: "officialAnswersSectionTitle")
                OfficialAnswersSection(configuration: configuration)
                    .padding(.bottom, Space.lg.value)
                SettingsSectionTitle(icon: "exclamationmark.triangle", title: "settingsDangerZone")
                SettingsResetCard(onReset: { showResetConfirmation = true })
            }
            .padding(Space.lg.value)
        }
        .scrollContentBackground(.hidden)
        .background(palette.canvas.ignoresSafeArea())
        .navigationTitle("settingsTitle")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog(
            String(localized: "settingsResetDialogTitle"),
            isPresented: $showResetConfirmation,
            titleVisibility: .visible
        ) {
            Button(String(localized: "settingsResetDialogConfirm"), role: .destructive) {
                resetSpacedRepetition(modelContext)
            }
            Button(String(localized: "settingsResetDialogCancel"), role: .cancel) {}
        } message: {
            Text(String(localized: "settingsResetDialogMessage"))
        }
    }
}

struct SettingsResetCard: View {
    @Environment(ThemeManager.self) private var themeManager
    private var palette: AppPalette { themeManager.palette }
    let onReset: () -> Void
    
    var body: some View {
        Button(action: onReset) {
            HStack(alignment: .center, spacing: Space.md.value) {
                Image(systemName: "arrow.counterclockwise")
                    .foregroundStyle(palette.danger)
                    .font(.system(size: 18, weight: .semibold, design: .rounded))
                VStack(alignment: .leading, spacing: Space.xs.value) {
                    Text("settingsResetLocalProgress")
                        .font(CivicText.headlineSM.font)
                        .foregroundStyle(palette.danger)
                    Text("settingsResetDialogMessage")
                        .font(CivicText.bodySM.font)
                        .foregroundStyle(palette.dimmed)
                        .multilineTextAlignment(.leading)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Space.lg.value)
        .cardStyle()
    }
}

#Preview {
    NavigationStack {
        SettingsView(configuration: OnboardingConfiguration(
            filingDate: Date(timeIntervalSince1970: 1_700_000_000),
            selectedTestVersion: .twoThousandTwentyFive,
            isSixtyFiveTwentyEligible: false,
            disclaimerAccepted: true,
            shuffleQuestions: false
        ))
    }
    .environment(ThemeManager())
    .environment(OfficialAnswersService())
    .modelContainer(for: [SavedOnboardingConfiguration.self, QuestionAttempt.self], inMemory: true)
}
