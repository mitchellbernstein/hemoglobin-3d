import SwiftUI
import HemoglobinMetal

#if os(macOS)
import AppKit

final class MeadowAppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}
#endif

/// Standalone cross-platform demo app launching the Hemoglobin-3D meadow onboarding experience.
@main
struct MeadowDemoApp: App {
    #if os(macOS)
    @NSApplicationDelegateAdaptor(MeadowAppDelegate.self) private var appDelegate
    #endif

    var body: some Scene {
        WindowGroup("Hemoglobin-3D Meadow") {
            HemoglobinOnboardingView()
            #if os(macOS)
                .frame(minWidth: 720, minHeight: 480)
            #endif
        }
        #if os(macOS)
        .defaultSize(width: 1040, height: 660)
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentMinSize)
        #endif
    }
}
