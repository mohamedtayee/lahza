import LahzaCore
import SwiftUI

struct ResultCardView: View {
    static let width: CGFloat = 420
    /// Transparent space around the card, so its shadow isn't clipped by the panel.
    static let shadowMargin: CGFloat = 28

    private static let maximumBodyHeight: CGFloat = 320
    private static let cornerRadius: CGFloat = 20

    @Bindable var model: ResultCardModel

    @State private var bodyHeight: CGFloat = 0
    @FocusState private var isInputFocused: Bool

    var body: some View {
        card
            .frame(width: Self.width)
            .fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
                model.onHeightChange(height + 2 * Self.shadowMargin)
            }
            .padding(Self.shadowMargin)
            .frame(maxHeight: .infinity, alignment: .top)
            .onAppear { isInputFocused = model.phase == .composing }
    }

    private var card: some View {
        let shape = RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous)
        return VStack(alignment: .leading, spacing: 12) {
            header
            if model.action.takesInput {
                inputField
            }
            switch model.phase {
            case .composing:
                EmptyView()
            case .streaming, .finished:
                resultBody
            case .failed(let message):
                failure(message)
            }
            if model.phase == .finished {
                footer
            }
        }
        .padding(16)
        .background {
            // The blur alone takes on whatever is behind the card. A wash of the window
            // color keeps light looking light and dark looking dark over any backdrop.
            VisualEffectBackground()
                .overlay(Color(nsColor: .windowBackgroundColor).opacity(0.6))
        }
        .clipShape(shape)
        .overlay { shape.strokeBorder(.primary.opacity(0.1)) }
        .shadow(color: .black.opacity(0.28), radius: 22, y: 10)
    }

    // MARK: - Sections

    private var header: some View {
        HStack(spacing: 10) {
            ActionBadge(action: model.action, size: 30, cornerRadius: 9)

            Text(model.action.title)
                .font(.system(size: 14, weight: .semibold))

            if model.phase == .streaming {
                ProgressView().controlSize(.small)
            }

            Spacer()

            if model.action.usesResultLanguage {
                languageMenu
            }

            if let thumbnail = model.thumbnail {
                Image(nsImage: thumbnail)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 44, height: 30)
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(.primary.opacity(0.15))
                    }
                    .accessibilityLabel("Captured screenshot")
            }

            Button(action: model.onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.secondary)
                    .frame(width: 22, height: 22)
                    .background(.primary.opacity(0.08), in: Circle())
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.cancelAction)
            .help("Close")
            .accessibilityLabel("Close")
        }
    }

    /// Changes the language of this card's result and writes it again.
    private var languageMenu: some View {
        Menu {
            Picker("Language", selection: Binding(get: { model.language }, set: { model.setLanguage($0) })) {
                ForEach(Language.menuNames(including: model.language), id: \.self) { name in
                    Text(Language.menuTitle(for: name)).tag(name)
                }
            }
            .pickerStyle(.inline)
            .labelsHidden()
        } label: {
            Label(model.language, systemImage: "globe")
                .font(.system(size: 12, weight: .medium))
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .padding(.horizontal, 8)
        .frame(height: 22)
        .background(.primary.opacity(0.08), in: Capsule())
        .help("Language of the result")
        .accessibilityLabel("Language of the result")
    }

    private var inputField: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .bottom, spacing: 8) {
                TextField(inputPlaceholder, text: $model.input, axis: .vertical)
                    .textFieldStyle(.plain)
                    .font(.system(size: 14))
                    .lineLimit(1...5)
                    .focused($isInputFocused)
                    .onSubmit(model.submitInput)

                Button(action: model.submitInput) {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 24, height: 24)
                        .background(model.action.gradient, in: Circle())
                }
                .buttonStyle(.plain)
                .opacity(model.canSubmitInput ? 1 : 0.35)
                .help("Send")
                .accessibilityLabel("Send")
            }
            .padding(.leading, 12)
            .padding(.trailing, 8)
            .padding(.vertical, 8)
            .background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            if model.action == .reply, model.phase == .composing {
                Text("Write it roughly, in any language. Leave it empty for a suggested reply.")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 4)
            }
        }
    }

    private var inputPlaceholder: String {
        switch model.action {
        case .reply: "What do you want to say?"
        default: model.content.isText ? "Ask anything about the selection" : "Ask anything about this area"
        }
    }

    private var resultBody: some View {
        ScrollView {
            Text(renderedText)
                .font(.system(size: 14))
                .lineSpacing(4)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .environment(\.layoutDirection, model.isRightToLeft ? .rightToLeft : .leftToRight)
                .padding(.horizontal, 4)
                .padding(.vertical, 2)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { bodyHeight = $0 }
        }
        .frame(height: min(max(bodyHeight, 24), Self.maximumBodyHeight))
    }

    private func failure(_ message: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(message, systemImage: "exclamationmark.triangle")
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if model.isMissingAPIKey {
                Button("Open Settings", systemImage: "gearshape", action: model.onOpenSettings)
                    .buttonStyle(PillButtonStyle(fill: Theme.accentGradient))
            } else {
                Button("Try again", systemImage: "arrow.clockwise", action: model.retry)
                    .buttonStyle(PillButtonStyle())
            }
        }
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 12) {
            Divider()

            HStack(spacing: 6) {
                if model.canReplace {
                    Button("Replace", systemImage: "arrow.triangle.2.circlepath", action: model.replace)
                        .buttonStyle(PillButtonStyle(fill: model.action.gradient))
                        .keyboardShortcut(.defaultAction)
                    copyButton(prominent: false)
                } else {
                    copyButton(prominent: true)
                        .keyboardShortcut(.defaultAction)
                }

                Spacer(minLength: 0)

                if model.action.supportsRefinement {
                    ForEach(Refinement.allCases) { refinement in
                        IconButton(title: refinement.title, systemImage: refinement.symbolName) {
                            model.refine(with: refinement)
                        }
                    }
                }
                IconButton(title: "Try again", systemImage: "arrow.clockwise", action: model.retry)
            }
        }
    }

    private func copyButton(prominent: Bool) -> some View {
        Button(
            model.didCopy ? "Copied" : "Copy",
            systemImage: model.didCopy ? "checkmark" : "doc.on.doc",
            action: model.copy
        )
        .buttonStyle(PillButtonStyle(fill: prominent ? model.action.gradient : nil))
    }

    // MARK: - Helpers

    /// The result with inline Markdown (bold, italics, code) applied. Line breaks are kept as written.
    private var renderedText: AttributedString {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        return (try? AttributedString(markdown: model.text, options: options)) ?? AttributedString(model.text)
    }
}

/// The card's labeled button. With a `fill` it is the primary action; without, a quiet neutral pill.
private struct PillButtonStyle: ButtonStyle {
    var fill: LinearGradient?

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(fill == nil ? AnyShapeStyle(.primary) : AnyShapeStyle(.white))
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(fill.map(AnyShapeStyle.init) ?? AnyShapeStyle(.primary.opacity(0.08)), in: shape)
            .opacity(configuration.isPressed ? 0.7 : 1)
            .contentShape(shape)
    }
}

/// A small icon-only button that shows its name when hovered.
private struct IconButton: View {
    let title: String
    let systemImage: String
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(isHovered ? .primary : .secondary)
                .frame(width: 30, height: 30)
                .background(.primary.opacity(isHovered ? 0.12 : 0.06), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .help(title)
        .accessibilityLabel(title)
    }
}
