//
//  SwiftyCitizenApp.swift
//  SwiftyCitizen
//
//  Created by andres paladines on 9/10/26.
//

import SwiftData
import SwiftUI
import SwiftyCitizenCore
import SwiftyCitizenNetworking

@main
struct SwiftyCitizenApp: App {
    @State private var themeManager = ThemeManager()
    // F1: Home deep-link to the Bookmarked scope. F4: tab-switch guard coordination.
    @State private var pendingNavigation = PendingNavigation()
    @State private var sessionCoordinator = SessionActivityCoordinator()
    // Dynamic official answers: downloaded snapshot + cache (spec T1). Refreshed on launch;
    // sessions read `current` when they are constructed.
    @State private var officialAnswers = OfficialAnswersService()

    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            SavedOnboardingConfiguration.self,
            StudySession.self,
            QuestionAttempt.self,
            Bookmark.self,
            ManualAnswerOverride.self,
        ])
        let modelConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)

        do {
            let container = try ModelContainer(for: schema, configurations: [modelConfiguration])
            #if FILL_USER_DATA
                let context = ModelContext(container)
                try DemoSeeder.seedIfNeeded(in: context)
            #endif
            return container
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(themeManager)
                .environment(pendingNavigation)
                .environment(sessionCoordinator)
                .environment(officialAnswers)
                // Scaling semantic base font so inherited-font Text/Label/Button reflow with Dynamic Type.
                // (Was pinned to an absolute 16pt rounded size, which froze Dynamic Type for the whole subtree.)
                .environment(\.font, .body)
                .tint(themeManager.palette.primary)
        }
        .modelContainer(sharedModelContainer)
    }
}
