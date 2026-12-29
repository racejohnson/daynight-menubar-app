import AppKit
import Testing
@testable import DayNight

@MainActor
struct PanelShortcutTests {
    @Test func commandNumbersExcludeOtherShortcuts() {
        for number in 1...9 {
            #expect(PanelCommand(characters: String(number), flags: [.command, .numericPad]) == .choose(number))
        }
        for flags: NSEvent.ModifierFlags in [[], .option, [.command, .control], [.command, .shift], [.command, .option]] {
            #expect(PanelCommand(characters: "1", flags: flags) == nil)
            #expect(PanelCommand(characters: "q", flags: flags) == nil)
        }
        for key in [nil, "", "0", "10", "x"] {
            #expect(PanelCommand(characters: key, flags: .command) == nil)
        }
        #expect(PanelCommand(characters: "W", flags: [.command, .capsLock]) == .close)
        #expect(PanelCommand(characters: "Q", flags: [.command, .capsLock]) == .quit)
    }

    @Test func releasingCommandKeepsPinnedHintsOnlyUntilDismissal() {
        let hints = PanelShortcuts()
        #expect(!hints.isShowing)
        hints.commandDown = true
        #expect(hints.isShowing)
        hints.pinned = true
        hints.commandDown = false
        #expect(hints.isShowing)
        hints.reset()
        #expect(!hints.isShowing)
        hints.commandDown = true
        hints.reset()
        #expect(!hints.isShowing)
    }
}
