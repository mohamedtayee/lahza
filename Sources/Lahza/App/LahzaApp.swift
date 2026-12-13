import AppKit
import SwiftUI

@main
struct LahzaApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra("Lahza", systemImage: "sparkles") {
            Button("Ask About Selection") { appDelegate.coordinator.askAboutSelection() }
                .keyboardShortcut(.space, modifiers: [.option, .shift])
            Button("Capture Screen Area") { appDelegate.coordinator.captureRegion() }
                .keyboardShortcut("s", modifiers: [.option, .shift])
            Divider()
            Button("Settings…") { appDelegate.coordinator.showSettings() }
                .keyboardShortcut(",")
            Button("Quit Lahza") { NSApp.terminate(nil) }
                .keyboardShortcut("q")
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let coordinator = AppCoordinator()

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Also set in Info.plist (LSUIElement); this covers running the bare executable.
        NSApp.setActivationPolicy(.accessory)
        coordinator.start()
    }
}
