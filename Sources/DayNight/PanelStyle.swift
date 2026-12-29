import AppKit
import SwiftUI

/// Shared dimensions for the glass panels, in points.
enum PanelMetrics {
    static let width: CGFloat = 312
    static let inset: CGFloat = 10
    static let rowHeight: CGFloat = 40
    static let rowGap: CGFloat = 2
    static let headerHeight: CGFloat = 24
    static let badge: CGFloat = 26
    static let trackHeight: CGFloat = 44
    static let trackInset: CGFloat = 13
}

extension View {
    func panelBadge(_ selection: Color?) -> some View {
        foregroundStyle(selection == nil ? AnyShapeStyle(.primary) : AnyShapeStyle(.white))
            .frame(width: PanelMetrics.badge, height: PanelMetrics.badge)
            .background {
                if let selection {
                    Circle().fill(selection.gradient)
                } else {
                    Circle().fill(.primary.opacity(0.075))
                }
            }
            .accessibilityHidden(true)
    }

    func panelRow(selection: Color?, hovered: Bool, focused: Bool) -> some View {
        modifier(RowSurface(selection: selection, hovered: hovered, focused: focused))
    }
}

/// The badge carries the colour. A light wash keeps both lines of text in
/// their usual ink, with a separate outline for keyboard focus.
private struct RowSurface: ViewModifier {
    let selection: Color?
    let hovered: Bool
    let focused: Bool
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        let strength = (scheme == .dark ? 0.22 : 0.12) + (hovered ? 0.06 : 0)
        content
            .frame(minHeight: PanelMetrics.rowHeight)
            .background {
                if let selection {
                    shape.fill(selection.opacity(strength))
                } else if hovered || focused {
                    shape.fill(.primary.opacity(0.07))
                }
            }
            .overlay {
                if focused {
                    shape.strokeBorder(Color.accentColor, lineWidth: 2)
                } else if contrast == .increased, selection != nil || hovered {
                    shape.strokeBorder(.primary.opacity(0.6), lineWidth: 1)
                }
            }
            .contentShape(Rectangle())
    }
}

struct SelectionMark: View {
    let tint: Color
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        Image(systemName: "checkmark")
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(contrast == .increased ? AnyShapeStyle(.primary) : AnyShapeStyle(tint))
            .frame(width: 16)
            .accessibilityHidden(true)
    }
}

struct Rule: View {
    var body: some View {
        Divider()
            .padding(.horizontal, PanelMetrics.inset)
            .padding(.vertical, 7)
    }
}

struct PanelNote: View {
    let text: String
    var symbol = "exclamationmark.circle"

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 7) {
            Image(systemName: symbol)
                .accessibilityHidden(true)
            Text(text)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.system(size: 11.5))
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, PanelMetrics.inset)
        .padding(.vertical, 8)
        .background(.primary.opacity(0.065), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

struct SwitchRow: View {
    let title: String
    var hint: String?
    @Binding var isOn: Bool
    @Environment(\.drawsSwitchesForPictures) private var drawsSwitch

    var body: some View {
        let toggle = Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 13))
                if let hint {
                    Text(hint)
                        .font(.system(size: 11))
                        .foregroundStyle(.primary.opacity(0.7))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 22, alignment: .leading)
        }
        if drawsSwitch {
            toggle.toggleStyle(DrawnSwitchStyle())
        } else {
            toggle.toggleStyle(.switch).controlSize(.mini)
        }
    }
}

extension EnvironmentValues {
    /// An off-screen window cannot show the system switch in its active state.
    @Entry var drawsSwitchesForPictures = false
}

private struct DrawnSwitchStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack {
            configuration.label
            Capsule()
                .fill(configuration.isOn ? AnyShapeStyle(Color(nsColor: .systemBlue)) : AnyShapeStyle(.primary.opacity(0.16)))
                .frame(width: 36, height: 17)
                .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                    Capsule()
                        .fill(.white)
                        .frame(width: 22, height: 13)
                        .shadow(color: .black.opacity(0.15), radius: 1, y: 0.5)
                        .padding(2)
                }
        }
    }
}

struct PanelFooter<Summary: View>: View {
    let appName: String
    @ViewBuilder let summary: Summary
    @Environment(PanelShortcuts.self) private var shortcuts
    @State private var hovering = false

    var body: some View {
        HStack(spacing: 0) {
            summary
                .foregroundStyle(.primary.opacity(0.72))
            Spacer(minLength: 4)
            ShortcutButton()
            Button {
                NSApp.terminate(nil)
            } label: {
                Text("Quit")
                    .fontWeight(.medium)
                    .foregroundStyle(.primary.opacity(hovering ? 1 : 0.8))
                    .opacity(shortcuts.isShowing ? 0 : 1)
                    .overlay {
                        if shortcuts.isShowing { PanelKeycap(key: "Q") }
                    }
                    .padding(.horizontal, 9)
                    .frame(height: 22)
                    .background(.primary.opacity(hovering ? 0.09 : 0), in: Capsule())
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .onHover { hovering = $0 }
            .accessibilityLabel("Quit \(appName)")
            .help("Quit \(appName) (⌘Q)")
        }
        .font(.system(size: 11.5))
        .padding(.leading, PanelMetrics.inset)
        .padding(.trailing, 1)
    }
}
