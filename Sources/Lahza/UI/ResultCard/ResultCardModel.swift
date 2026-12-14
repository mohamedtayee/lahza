import AppKit
import NaturalLanguage
import LahzaCore
import SwiftUI

/// Drives one result card: runs the request, accumulates the streamed text, and
/// handles the follow-up actions.
@MainActor
@Observable
final class ResultCardModel {
    enum Phase: Equatable {
        /// Waiting for the user to type: a question for Ask, what to say for Reply.
        case composing
        case streaming
        case finished
        case failed(message: String)
    }

    let action: Action
    let content: CapturedContent
    /// A preview of the captured screenshot, when the content is an image.
    let thumbnail: NSImage?

    private(set) var phase: Phase
    private(set) var text = ""
    private(set) var isMissingAPIKey = false
    private(set) var didCopy = false
    /// The language this card's result is written in. Starts as the one chosen in Settings and
    /// can be changed for this card alone.
    private(set) var language: String
    var input = ""

    @ObservationIgnored var onClose: () -> Void = {}
    @ObservationIgnored var onReplace: (String) -> Void = { _ in }
    @ObservationIgnored var onOpenSettings: () -> Void = {}
    @ObservationIgnored var onHeightChange: (CGFloat) -> Void = { _ in }

    private let settings: AppSettings
    private var lastPrompt: Prompt?
    private var request: Task<Void, Never>?
    private var copyFeedback: Task<Void, Never>?

    init(action: Action, content: CapturedContent, settings: AppSettings) {
        self.action = action
        self.content = content
        self.settings = settings
        language = settings.userLanguage
        phase = action.takesInput ? .composing : .streaming
        thumbnail =
            if case .image(let pngData) = content { NSImage(data: pngData) } else { nil }
    }

    /// Replacing only makes sense when there is a text selection to replace.
    var canReplace: Bool {
        content.isText && action.producesReplacement
    }

    var isRightToLeft: Bool {
        guard let language = NLLanguageRecognizer.dominantLanguage(for: String(text.prefix(200))) else {
            return false
        }
        return Locale.Language(identifier: language.rawValue).characterDirection == .rightToLeft
    }

    var canSubmitInput: Bool {
        action.allowsEmptyInput || !input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Sends the request right away, unless the action first needs input from the user.
    func start() {
        guard !action.takesInput else { return }
        run(promptBuilder.prompt(for: action, content: content))
    }

    func submitInput() {
        guard canSubmitInput else { return }
        run(promptBuilder.prompt(for: action, content: content, input: input))
    }

    /// Writes the result again in another language, without changing the one in Settings.
    func setLanguage(_ language: String) {
        guard action.usesResultLanguage, language != self.language else { return }
        self.language = language
        start()
    }

    func refine(with refinement: Refinement) {
        guard phase == .finished, !text.isEmpty else { return }
        run(promptBuilder.prompt(refining: text, with: refinement))
    }

    func retry() {
        if let lastPrompt {
            run(lastPrompt)
        } else {
            start()
        }
    }

    func copy() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)

        didCopy = true
        copyFeedback?.cancel()
        copyFeedback = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1.4))
            guard !Task.isCancelled else { return }
            self?.didCopy = false
        }
    }

    func replace() {
        onReplace(text)
    }

    func cancel() {
        request?.cancel()
    }

    #if DEBUG
        func showSample(_ text: String) {
            guard !action.takesInput else { return }
            self.text = text
            phase = .finished
        }
    #endif

    private var promptBuilder: PromptBuilder {
        PromptBuilder(userLanguage: language)
    }

    private func run(_ prompt: Prompt) {
        request?.cancel()
        lastPrompt = prompt
        text = ""

        guard let apiKey = settings.apiKey else {
            isMissingAPIKey = true
            phase = .failed(message: "Add your \(settings.provider.company) API key in Settings to start using Lahza.")
            return
        }
        isMissingAPIKey = false
        phase = .streaming

        let client = settings.provider.client(apiKey: apiKey, model: settings.model)
        request = Task { [weak self] in
            do {
                for try await chunk in client.stream(prompt) {
                    self?.text += chunk
                }
                self?.phase = .finished
            } catch {
                guard !Task.isCancelled else { return }
                self?.phase = .failed(message: error.localizedDescription)
            }
        }
    }
}
