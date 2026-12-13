import LahzaCore
import SwiftUI

@MainActor
@Observable
final class ActionBarModel {
    var actions: [Action] = []
    var highlightedIndex: Int?
    /// Drives the appear animation.
    var isShown = false
    /// Which side of the bar the hovered action's name appears on: the side facing away
    /// from the selection, so the name never covers the selected text.
    var labelSide: BarPlacement.Side = .above

    @ObservationIgnored var onSelect: (Action) -> Void = { _ in }
    @ObservationIgnored var onHover: (Bool) -> Void = { _ in }
}

/// A compact row of actions that appears next to the selection.
struct ActionBarView: View {
    static let itemSize: CGFloat = 34
    private static let spacing: CGFloat = 6
    private static let padding: CGFloat = 6

    /// Transparent space around the bar inside its panel, for the shadow and the hover labels.
    static let margin = CGSize(width: 40, height: 44)

    static func barSize(itemCount: Int) -> CGSize {
        let count = CGFloat(itemCount)
        return CGSize(
            width: count * itemSize + max(count - 1, 0) * spacing + 2 * padding,
            height: itemSize + 2 * padding
        )
    }

    let model: ActionBarModel

    var body: some View {
        HStack(spacing: Self.spacing) {
            ForEach(Array(model.actions.enumerated()), id: \.element) { index, action in
                ActionBarItem(
                    action: action,
                    isHighlighted: model.highlightedIndex == index,
                    labelSide: model.labelSide
                )
                .onHover { hovering in
                    if hovering {
                        model.highlightedIndex = index
                    } else if model.highlightedIndex == index {
                        model.highlightedIndex = nil
                    }
                }
                .onTapGesture { model.onSelect(action) }
            }
        }
        .padding(Self.padding)
        .background {
            VisualEffectBackground()
                .overlay(Color(nsColor: .windowBackgroundColor).opacity(0.6))
                .clipShape(Capsule())
        }
        .overlay { Capsule().strokeBorder(.primary.opacity(0.1)) }
        .shadow(color: .black.opacity(0.22), radius: 14, y: 6)
        .onHover { model.onHover($0) }
        .scaleEffect(model.isShown ? 1 : 0.88)
        .opacity(model.isShown ? 1 : 0)
        .animation(.spring(response: 0.24, dampingFraction: 0.78), value: model.isShown)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct ActionBarItem: View {
    let action: Action
    let isHighlighted: Bool
    let labelSide: BarPlacement.Side

    var body: some View {
        let size = ActionBarView.itemSize
        ActionBadge(action: action, size: size, cornerRadius: size / 2)
            .shadow(color: action.tint.opacity(isHighlighted ? 0.5 : 0), radius: 8, y: 3)
            .scaleEffect(isHighlighted ? 1.16 : 1)
            .overlay(alignment: labelSide == .above ? .top : .bottom) {
                // The name appears only for the action under the pointer.
                if isHighlighted {
                    label.transition(.opacity)
                }
            }
            .animation(.spring(response: 0.22, dampingFraction: 0.72), value: isHighlighted)
            .contentShape(Circle())
            .accessibilityElement()
            .accessibilityLabel(action.title)
            .accessibilityAddTraits(.isButton)
    }

    /// A tooltip-style pill, inverted against the appearance so it reads over anything.
    private var label: some View {
        Text(action.title)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(Color(nsColor: .windowBackgroundColor))
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(.primary.opacity(0.88), in: Capsule())
            .fixedSize()
            .offset(y: labelSide == .above ? -34 : 34)
    }
}
