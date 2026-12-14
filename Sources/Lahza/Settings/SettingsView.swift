import LahzaCore
import ServiceManagement
import SwiftUI

struct SettingsView: View {
    @Bindable var settings: AppSettings

    @State private var apiKeyDraft = ""
    @State private var hasSavedKey = false
    @State private var keySaveFailed = false
    @State private var hasAccessibility = Permissions.hasAccessibility
    @State private var hasScreenRecording = false
    @State private var launchesAtLogin = false

    var body: some View {
        Form {
            if !hasAccessibility {
                // The shortcut lands here when it can't read the selection, so say why up front.
                Section {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Lahza needs Accessibility access").fontWeight(.semibold)
                            Text("Without it, \(Shortcut.askAboutSelection.display) can't read the text you selected. Turn on Lahza in System Settings, then press the shortcut again.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("Grant…", action: grantAccessibility)
                    }
                }
            }

            Section {
                Picker("Provider", selection: $settings.provider) {
                    ForEach(Provider.allCases) { provider in
                        Text(provider.displayName).tag(provider)
                    }
                }
                .pickerStyle(.segmented)
                .onChange(of: settings.provider) { reloadKeyState() }
                SecureField(
                    "API key", text: $apiKeyDraft,
                    prompt: Text(hasSavedKey ? "Saved in your keychain" : settings.provider.keyPlaceholder)
                )
                .onSubmit(saveKey)
                HStack {
                    Link("Get an API key", destination: settings.provider.keysURL)
                    Spacer()
                    if keySaveFailed {
                        Text("Couldn't save to the keychain.").foregroundStyle(.red)
                    }
                    if hasSavedKey {
                        Button("Remove", role: .destructive, action: removeKey)
                    }
                    Button("Save", action: saveKey)
                        .disabled(apiKeyDraft.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                Picker("Model", selection: $settings.model) {
                    ForEach(settings.provider.models) { model in
                        Text("\(model.displayName) · \(model.summary)").tag(model)
                    }
                }
            } header: {
                Text("AI")
            } footer: {
                Text("Lahza sends your selection straight to \(settings.provider.company) with your own key. Nothing passes through another server.")
            }

            Section("Behavior") {
                Picker("Appearance", selection: $settings.appearance) {
                    ForEach(AppearanceMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                Picker("Explain and translate into", selection: $settings.userLanguage) {
                    ForEach(Language.menuNames(including: settings.userLanguage), id: \.self) { name in
                        Text(Language.menuTitle(for: name)).tag(name)
                    }
                }
                Toggle("Show the action bar after selecting text", isOn: $settings.showsBarOnSelection)
                Toggle("Open at login", isOn: $launchesAtLogin)
                    .onChange(of: launchesAtLogin) { _, enabled in setLaunchAtLogin(enabled) }
            }

            Section("Shortcuts") {
                LabeledContent("Ask about the selection", value: Shortcut.askAboutSelection.display)
                LabeledContent("Capture a screen area", value: Shortcut.captureRegion.display)
            }

            Section {
                PermissionRow(
                    title: "Accessibility",
                    detail: "Reads the text you select and pastes results back.",
                    isGranted: hasAccessibility,
                    grant: grantAccessibility
                )
                PermissionRow(
                    title: "Screen Recording",
                    detail: "Captures the screen area you drag over.",
                    isGranted: hasScreenRecording,
                    grant: {
                        Permissions.requestScreenRecording()
                        Permissions.openScreenRecordingSettings()
                    }
                )
            } header: {
                Text("Permissions")
            } footer: {
                Text("Screen Recording takes effect after you quit and reopen Lahza.")
            }

            Section("About") {
                LabeledContent(AppInfo.name, value: "Version \(AppInfo.version)")
                LabeledContent("Made by", value: AppInfo.Author.name)
                if let linkedIn = AppInfo.Author.linkedIn {
                    LabeledContent("LinkedIn") {
                        Link(linkedIn.path.split(separator: "/").last.map(String.init) ?? "Profile", destination: linkedIn)
                    }
                }
                if let emailURL = AppInfo.Author.emailURL {
                    LabeledContent("Email") {
                        Link(AppInfo.Author.email, destination: emailURL)
                    }
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 480)
        .fixedSize(horizontal: false, vertical: true)
        .task {
            reloadKeyState()
            launchesAtLogin = SMAppService.mainApp.status == .enabled
            // Permissions are granted in System Settings, so poll while this window is open.
            while !Task.isCancelled {
                hasAccessibility = Permissions.hasAccessibility
                hasScreenRecording = Permissions.hasScreenRecording
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    private func grantAccessibility() {
        Permissions.requestAccessibility()
        Permissions.openAccessibilitySettings()
    }

    /// Each provider has its own key, so the field starts over when the provider changes.
    private func reloadKeyState() {
        apiKeyDraft = ""
        keySaveFailed = false
        hasSavedKey = settings.apiKey != nil
    }

    private func saveKey() {
        let key = apiKeyDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { return }
        keySaveFailed = !KeychainStore.saveAPIKey(key, for: settings.provider)
        if !keySaveFailed {
            hasSavedKey = true
            apiKeyDraft = ""
        }
    }

    private func removeKey() {
        KeychainStore.saveAPIKey("", for: settings.provider)
        hasSavedKey = false
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        guard enabled != (SMAppService.mainApp.status == .enabled) else { return }
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            // Registration fails when Lahza isn't running from an app bundle; reflect the real state.
            launchesAtLogin = SMAppService.mainApp.status == .enabled
        }
    }
}

private struct PermissionRow: View {
    let title: String
    let detail: String
    let isGranted: Bool
    let grant: () -> Void

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if isGranted {
                Label("Granted", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            } else {
                Button("Grant…", action: grant)
            }
        }
    }
}
