import SwiftUI
import CrimsonMetal

/// Standalone cross-platform demo app launching the Crimson3D meadow onboarding experience.
@main
struct MeadowDemoApp: App {
    var body: some Scene {
        WindowGroup("Crimson3D Meadow") {
            CrimsonOnboardingView()
            #if os(macOS)
                .frame(minWidth: 720, minHeight: 480)
            #endif
        }
        #if os(macOS)
        .defaultSize(width: 1040, height: 660)
        .windowResizability(.contentMinSize)
        #endif
    }
}
