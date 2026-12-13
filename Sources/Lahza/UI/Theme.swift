import LahzaCore
import SwiftUI

/// Lahza's colors. Surfaces stay neutral and follow the light or dark appearance;
/// color is reserved for the action badges and the primary button.
enum Theme {
    /// Lahza's own color: the region outline and the app's marks.
    static let accent = Color(hex: 0x6B57F0)
    static let accentGradient = gradient(from: 0x9B8CFF, to: 0x6B57F0)

    static func gradient(from top: UInt32, to bottom: UInt32) -> LinearGradient {
        LinearGradient(colors: [Color(hex: top), Color(hex: bottom)], startPoint: .top, endPoint: .bottom)
    }
}

extension Action {
    /// Each action keeps one color everywhere it appears, so it is recognizable at a glance.
    var tint: Color {
        Color(hex: palette.bottom)
    }

    var gradient: LinearGradient {
        Theme.gradient(from: palette.top, to: palette.bottom)
    }

    private var palette: (top: UInt32, bottom: UInt32) {
        switch self {
        case .explain: (0xFFB648, 0xFF8A00)
        case .translate: (0x55A8FF, 0x0A6CFF)
        case .rewrite: (0x3DDC97, 0x12B76A)
        case .reply: (0xFF74A8, 0xF0357A)
        case .extractText: (0x45D3D8, 0x0EA5B7)
        case .ask: (0x9B8CFF, 0x6B57F0)
        }
    }
}

extension Color {
    /// A color from a hex value such as `0x6B57F0`.
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

/// The colored mark of an action: a white glyph on the action's gradient.
/// A `cornerRadius` of half the size makes it a circle.
struct ActionBadge: View {
    let action: Action
    let size: CGFloat
    let cornerRadius: CGFloat

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        shape
            .fill(action.gradient)
            .overlay {
                // A soft highlight along the top edge gives the badge some depth.
                shape.strokeBorder(
                    LinearGradient(colors: [.white.opacity(0.45), .white.opacity(0)], startPoint: .top, endPoint: .center),
                    lineWidth: 1
                )
            }
            .overlay {
                Image(systemName: action.symbolName)
                    .font(.system(size: size * 0.42, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .frame(width: size, height: size)
    }
}
