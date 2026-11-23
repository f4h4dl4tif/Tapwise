import SwiftUI

/// Rounded, colored symbol tile used throughout the app.
struct SymbolTile: View {
    let symbol: String
    var color: Color = .accentColor
    var size: CGFloat = 32

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
            .fill(color.gradient)
            .frame(width: size, height: size)
            .overlay(Image(systemName: symbol).font(.system(size: size * 0.46, weight: .semibold)).foregroundStyle(.white))
    }
}

/// A white rounded card with a hairline border.
struct Card<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color(nsColor: .controlBackgroundColor)))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.primary.opacity(0.07)))
    }
}

struct PaneHeader: View {
    let eyebrow: String
    let title: String
    let subtitle: String
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(eyebrow).font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.accentColor)
            Text(title).font(.system(size: 30, weight: .bold)).tracking(-0.6)
            Text(subtitle).font(.system(size: 14)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.bottom, 8)
    }
}

extension ActionCategory {
    var color: Color {
        switch self {
        case .screenshots: return .blue
        case .media: return .pink
        case .display: return .orange
        case .custom: return .purple
        case .windows: return .teal
        case .lock: return .indigo
        case .connectivity: return .cyan
        case .system: return .gray
        case .presenter: return .orange
        case .ai: return .purple
        case .developer: return .mint
        case .home: return .yellow
        case .accessibility: return .blue
        }
    }
}

extension ActionKind {
    var color: Color { self == .none ? .secondary : category.color }
}

struct PillButtonStyle: ButtonStyle {
    var prominent = true
    func makeBody(configuration: Configuration) -> some View {
        PillBody(label: configuration.label, prominent: prominent, pressed: configuration.isPressed)
    }

    private struct PillBody<L: View>: View {
        let label: L
        let prominent: Bool
        let pressed: Bool
        @ObservedObject private var state = AppState.shared
        var body: some View {
            let base = label
                .font(.system(size: 13, weight: .semibold))
                .padding(.horizontal, 16).padding(.vertical, 7)
                .foregroundStyle(prominent ? Color.white : Color.accentColor)
            if state.useGlass, #available(macOS 26, *) {
                // Liquid Glass capsule: accent-tinted when prominent, clear otherwise.
                base
                    .glassEffect(prominent ? .regular.tint(.accentColor).interactive() : .regular.interactive(), in: Capsule())
                    .opacity(pressed ? 0.85 : 1)
                    .contentShape(Capsule())
            } else {
                base
                    .background(Capsule().fill(prominent ? Color.accentColor : Color.accentColor.opacity(0.12)))
                    .opacity(pressed ? 0.75 : 1)
                    .contentShape(Capsule())
            }
        }
    }
}

// MARK: - Liquid Glass (macOS 26+)

enum GlassTheme {
    static var available: Bool { if #available(macOS 26, *) { return true } else { return false } }
}

extension View {
    /// Draws Liquid Glass in `shape` when `on` (and on macOS 26+); otherwise leaves the view unchanged.
    @ViewBuilder func glassSurface<S: Shape>(_ on: Bool, in shape: S) -> some View {
        if on, #available(macOS 26, *) { self.glassEffect(.regular, in: shape) } else { self }
    }
}

/// Lays out children left to right, wrapping onto new lines.
struct FlowLayout: Layout {
    var spacing: CGFloat = 6
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxW = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowH: CGFloat = 0, widest: CGFloat = 0
        for v in subviews {
            let size = v.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > maxW { x = 0; y += rowH + spacing; rowH = 0 }
            x += size.width + spacing
            rowH = max(rowH, size.height)
            widest = max(widest, x - spacing)
        }
        return CGSize(width: proposal.width ?? widest, height: y + rowH)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowH: CGFloat = 0
        for v in subviews {
            let size = v.sizeThatFits(.unspecified)
            if x > bounds.minX && x + size.width > bounds.maxX { x = bounds.minX; y += rowH + spacing; rowH = 0 }
            v.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowH = max(rowH, size.height)
        }
    }
}

/// Subtle lift on hover for clickable tiles and cards.
struct HoverLift: ViewModifier {
    @State private var hovering = false
    var cornerRadius: CGFloat = 12
    func body(content: Content) -> some View {
        content
            .overlay(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(Color.primary.opacity(hovering ? 0.04 : 0)).allowsHitTesting(false))
            .scaleEffect(hovering ? 1.01 : 1)
            .animation(.easeOut(duration: 0.12), value: hovering)
            .onHover { hovering = $0 }
    }
}

extension View {
    func hoverLift(_ radius: CGFloat = 12) -> some View { modifier(HoverLift(cornerRadius: radius)) }
}
