import AppKit
import ApplicationServices

/// The two macOS privacy permissions Lahza depends on.
@MainActor
enum Permissions {
    /// Needed to read the selected text of other apps and to paste a result back.
    static var hasAccessibility: Bool {
        AXIsProcessTrusted()
    }

    /// Needed to capture a region of the screen.
    static var hasScreenRecording: Bool {
        CGPreflightScreenCaptureAccess()
    }

    /// Shows the system prompt that sends the user to the Accessibility settings.
    static func requestAccessibility() {
        // The literal value of `kAXTrustedCheckOptionPrompt`, which is not concurrency-safe to reference.
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        AXIsProcessTrustedWithOptions(options)
    }

    /// Shows the system prompt for Screen Recording the first time, and does nothing afterwards.
    static func requestScreenRecording() {
        CGRequestScreenCaptureAccess()
    }

    static func openAccessibilitySettings() {
        openPrivacyPane("Privacy_Accessibility")
    }

    static func openScreenRecordingSettings() {
        openPrivacyPane("Privacy_ScreenCapture")
    }

    private static func openPrivacyPane(_ anchor: String) {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(anchor)") else {
            return
        }
        NSWorkspace.shared.open(url)
    }
}
