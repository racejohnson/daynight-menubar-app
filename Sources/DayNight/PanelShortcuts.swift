import AppKit
import SwiftUI

/// Each panel owns its hints. Holding Command peeks, the keyboard button
/// keeps them up until dismissal. Nothing listens outside the key panel.
@MainActor @Observable
final class PanelShortcuts {
    var pinned: Bool
    var commandDown = false
    var isShowing: Bool { pinned || commandDown }

    init(pinned: Bool = false) {
        self.pinned = pinned
    }

    func reset() {
        pinned = false
        commandDown = false
    }
}

enum PanelCommand: Equatable {
    case choose(Int)
    case close
    case quit

    static func matches(_ flags: NSEvent.ModifierFlags) -> Bool {
        flags.intersection([.command, .shift, .option, .control]) == .command
    }

    init?(characters: String?, flags: NSEvent.ModifierFlags) {
        guard Self.matches(flags), let key = characters?.lowercased(), key.count == 1 else { return nil }
        switch key {
        case "w": self = .close
        case "q": self = .quit
        default:
            guard let number = Int(key), (1...9).contains(number) else { return nil }
            self = .choose(number)
        }
    }
}

/// The keycap uses the checkmark's column without pushing the text around.
struct PanelKeycap: View {
    let key: String
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 5, style: .continuous)
        Text("⌘\(key)")
            .font(.system(size: 10.5, weight: .medium).monospacedDigit())
            .foregroundStyle(.primary)
            .frame(width: 27, height: 18)
            .background(.background.opacity(0.72), in: shape)
            .overlay(shape.strokeBorder(.primary.opacity(contrast == .increased ? 0.6 : 0.20), lineWidth: 0.5))
            .fixedSize()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

struct ShortcutButton: View {
    @Environment(PanelShortcuts.self) private var shortcuts
    @State private var hovering = false

    var body: some View {
        Button {
            shortcuts.pinned.toggle()
        } label: {
            Image(systemName: "keyboard")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(shortcuts.isShowing ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary.opacity(hovering ? 1 : 0.7)))
                .frame(width: 30, height: 22)
                .background(.primary.opacity(hovering || shortcuts.isShowing ? 0.08 : 0), in: Capsule())
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(shortcuts.pinned ? "Hide keyboard shortcuts" : "Show keyboard shortcuts or hold ⌘")
        .accessibilityLabel("Keyboard shortcuts")
        .accessibilityValue(shortcuts.pinned ? "Shown" : "Hidden")
        .accessibilityHint("Hold Command to show shortcuts temporarily")
    }
}
