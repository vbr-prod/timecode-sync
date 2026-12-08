import SwiftUI
import AppKit

enum InterfaceStyle {
    static let spacing: CGFloat = 8
    static let inset: CGFloat = 20
    static let panelRadius: CGFloat = 13
    static let controlRadius: CGFloat = 8
    static let accent = adaptive(0x086BDD, 0x4A9EFF, highContrastLight: 0x0053B8)
    static let canvas = adaptive(0xFDFDFD, 0x141517)
    static let panel = adaptive(0xF5F5F6, 0x202124)
    static let control = adaptive(0xEAEAEC, 0x2E3034)
    static let hover = adaptive(0xE2E7EF, 0x373D46)
    static let pressed = adaptive(0xD5DFEC, 0x424B58)
    static let line = adaptive(0xE5E5E7, 0x34363A, highContrastLight: 0xBDBDC2, highContrastDark: 0x62656B)
    static let muted = adaptive(0x65676D, 0xB6B8C0, highContrastLight: 0x45464B)
    static let primaryButtonText = adaptive(0xFFFFFF, 0x10151D)
    static let success = adaptive(0x247344, 0x67D69A)
    static let warning = adaptive(0x9C332A, 0xFF9A8F)

    static let title = Font.system(size: 24, weight: .light)
    static let heading = Font.system(size: 15, weight: .semibold)
    static let caption = Font.system(size: 11)

    private static func adaptive(
        _ light: UInt32, _ dark: UInt32,
        highContrastLight: UInt32? = nil, highContrastDark: UInt32? = nil
    ) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let match = appearance.bestMatch(from: [
                .accessibilityHighContrastDarkAqua, .accessibilityHighContrastAqua, .darkAqua, .aqua
            ])
            let hex: UInt32
            switch match {
            case .accessibilityHighContrastDarkAqua: hex = highContrastDark ?? dark
            case .accessibilityHighContrastAqua: hex = highContrastLight ?? light
            case .darkAqua: hex = dark
            default: hex = light
            }
            return NSColor(
                srgbRed: CGFloat((hex >> 16) & 255) / 255,
                green: CGFloat((hex >> 8) & 255) / 255,
                blue: CGFloat(hex & 255) / 255,
                alpha: 1
            )
        })
    }
}

extension View {
    func workspaceFrame(padding: CGFloat = InterfaceStyle.inset) -> some View {
        self.padding(padding)
            .frame(width: 620, height: 430)
            .background(InterfaceStyle.canvas)
            .tint(InterfaceStyle.accent)
    }

    func controlPanel() -> some View {
        background(InterfaceStyle.panel, in: RoundedRectangle(cornerRadius: InterfaceStyle.panelRadius))
    }
}

struct ConsoleButtonStyle: ButtonStyle {
    enum Kind { case standard, primary, row }
    var kind: Kind = .standard

    func makeBody(configuration: Configuration) -> some View {
        Face(configuration: configuration, kind: kind)
    }

    private struct Face: View {
        let configuration: Configuration
        let kind: Kind
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        @State private var hovering = false

        private var background: Color {
            switch kind {
            case .primary:
                return InterfaceStyle.accent.opacity(configuration.isPressed ? 0.78 : hovering ? 0.9 : 1)
            case .standard:
                return configuration.isPressed ? InterfaceStyle.pressed : hovering ? InterfaceStyle.hover : InterfaceStyle.control
            case .row:
                return configuration.isPressed ? InterfaceStyle.pressed : hovering ? InterfaceStyle.hover : .clear
            }
        }

        var body: some View {
            configuration.label
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(kind == .primary ? InterfaceStyle.primaryButtonText : Color.primary)
                .padding(.horizontal, kind == .row ? 0 : 12)
                .frame(minHeight: kind == .row ? 0 : 28)
                .background(background, in: RoundedRectangle(cornerRadius: InterfaceStyle.controlRadius))
                .contentShape(Rectangle())
                .opacity(isEnabled ? 1 : 0.5)
                .onHover { hovering = isEnabled && $0 }
                .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: hovering)
        }
    }
}

struct ScreenHeader: View {
    let title: String
    var progress: String? = nil
    var backTitle: String? = nil
    var back: (() -> Void)? = nil
    var backDisabled = false

    var body: some View {
        ZStack {
            Text(title)
                .font(InterfaceStyle.title)
                .lineLimit(1)
                .accessibilityAddTraits(.isHeader)
            HStack {
                if let backTitle, let back {
                    Button(action: back) {
                        Label(backTitle, systemImage: "chevron.left")
                            .font(InterfaceStyle.caption.weight(.medium))
                            .fixedSize()
                    }
                    .buttonStyle(ConsoleButtonStyle())
                    .disabled(backDisabled)
                }
                Spacer()
                if let progress {
                    Text(progress)
                        .font(InterfaceStyle.caption.monospacedDigit())
                        .foregroundStyle(InterfaceStyle.muted)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(InterfaceStyle.control, in: RoundedRectangle(cornerRadius: 6))
                }
            }
        }
        .frame(height: 34)
    }
}

struct StepArrow: View {
    let symbol: String
    let label: String
    let visible: Bool
    var blocked = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Color.clear.overlay {
                Image(systemName: symbol)
                    .font(.system(size: 13, weight: .semibold))
                    .frame(width: 34, height: 34)
                    .background(InterfaceStyle.control, in: RoundedRectangle(cornerRadius: InterfaceStyle.controlRadius))
            }
            .frame(width: 64)
            .contentShape(Rectangle())
        }
        .buttonStyle(ConsoleButtonStyle(kind: .row))
        .accessibilityLabel(label)
        .help(label)
        .disabled(!visible || blocked)
        .opacity(visible ? 1 : 0)
        .accessibilityHidden(!visible)
    }
}
