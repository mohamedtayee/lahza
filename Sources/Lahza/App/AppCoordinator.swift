import AppKit
import LahzaCore

/// Wires the pieces together: shortcuts and selection changes show the action bar,
/// and picking an action opens a result card.
@MainActor
final class AppCoordinator {
    let settings = AppSettings()

    private let hotKeys = HotKeyCenter()
    private let selectionMonitor = SelectionMonitor()
    private let regionSelector = RegionSelector()
    private let actionBar = ActionBarController()
    private let resultCard: ResultCardController
    private let settingsWindow: SettingsWindowController

    init() {
        resultCard = ResultCardController(settings: settings)
        settingsWindow = SettingsWindowController(settings: settings)
    }

    func start() {
        settings.applyAppearance()

        actionBar.onSelect = { [weak self] action, content, anchor in
            self?.resultCard.present(action, for: content, topLeft: anchor)
        }
        resultCard.onOpenSettings = { [weak self] in self?.showSettings() }

        hotKeys.register(.askAboutSelection) { [weak self] in self?.askAboutSelection() }
        hotKeys.register(.captureRegion) { [weak self] in self?.captureRegion() }

        selectionMonitor.isEnabled = { [weak self] in self?.settings.showsBarOnSelection ?? false }
        selectionMonitor.onSelection = { [weak self] selection, pointer in
            self?.actionBar.present(
                for: .text(selection.text),
                selectionBounds: selection.bounds,
                pointer: pointer,
                takesKeyboardFocus: false
            )
        }
        selectionMonitor.start()

        #if DEBUG
            if let demo = ProcessInfo.processInfo.environment["LAHZA_DEMO"] {
                presentDemo(named: demo)
                return
            }
        #endif

        // First run: Lahza can't do anything useful until it has a key and Accessibility access.
        if settings.apiKey == nil || !Permissions.hasAccessibility {
            showSettings()
        }
    }

    #if DEBUG
        /// Shows a piece of UI with sample content, so it can be worked on without a key,
        /// permissions, or a selection. `LAHZA_DEMO` is `bar`, `bar-hover`, `settings`, or an action
        /// name; `LAHZA_APPEARANCE` is `light` or `dark`.
        private func presentDemo(named name: String) {
            if let mode = ProcessInfo.processInfo.environment["LAHZA_APPEARANCE"].flatMap(AppearanceMode.init) {
                NSApplication.shared.appearance = mode.appearance
            }
            let content = CapturedContent.text("We need to move the launch to next week.")
            let sample = "We're pushing the launch to next week. The payment flow still has two open bugs, and QA hasn't signed off yet."
            let center = NSScreen.main.map { NSPoint(x: $0.frame.midX, y: $0.frame.midY) } ?? .zero
            Task {
                // Wait out the app activation changes that happen during launch.
                try? await Task.sleep(for: .seconds(1))
                if name == "settings" {
                    showSettings()
                } else if let action = Action(rawValue: name) {
                    resultCard.presentSample(action, for: content, topLeft: center, text: sample)
                } else {
                    actionBar.present(for: content, selectionBounds: nil, pointer: center, takesKeyboardFocus: true)
                    if name == "bar-hover" {
                        try? await Task.sleep(for: .milliseconds(300))
                        actionBar.highlightItem(at: 1)
                    }
                }
            }
        }
    #endif

    /// Shows the action bar for the text selected in the frontmost app.
    func askAboutSelection() {
        guard Permissions.hasAccessibility else {
            // Settings explains the permission and has the button that asks for it;
            // prompting here would nag on every key press.
            showSettings()
            return
        }
        Task {
            guard let selection = await SelectionReader.selection() else {
                NSSound.beep()
                return
            }
            actionBar.present(
                for: .text(selection.text),
                selectionBounds: selection.bounds,
                pointer: NSEvent.mouseLocation,
                takesKeyboardFocus: true
            )
        }
    }

    /// Lets the user drag over a screen area, then shows the action bar for the screenshot.
    func captureRegion() {
        guard Permissions.hasScreenRecording else {
            Permissions.requestScreenRecording()
            showSettings()
            return
        }
        actionBar.dismiss()
        Task {
            guard let region = await regionSelector.select() else { return }
            do {
                let pngData = try await ScreenCapturer.capturePNG(of: region)
                actionBar.present(
                    for: .image(pngData: pngData),
                    selectionBounds: region,
                    pointer: NSEvent.mouseLocation,
                    takesKeyboardFocus: true
                )
            } catch {
                NSSound.beep()
                NSLog("Lahza: screen capture failed: \(error.localizedDescription)")
            }
        }
    }

    func showSettings() {
        settingsWindow.show()
    }
}
