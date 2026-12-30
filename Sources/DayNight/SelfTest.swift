import AppKit
import DayNightCore

/// `--selftest`: puts the real item in the menu bar and opens the real panel,
/// on a made-up Mac, and drives them with synthetic mouse events the way a
/// hand would. It checks the parts unit tests cannot reach: that clicks on
/// the item swap modes and open and close the panel, that a click on a row
/// fades to it, and that the sliders follow the pointer. The real brightness
/// is never touched.
@MainActor
enum SelfTest {
    static func run(demo: Demo, panel: PanelController, button: NSStatusBarButton) {
        let model = demo.model
        panel.dismissesForOutsideActivity = false
        Task {
            // Let the item take its place in the menu bar, and the model read the hardware.
            try? await Task.sleep(for: .milliseconds(1200))
            guard let bar = button.window else {
                print("selftest: FAIL · the item has no window")
                Demo.cleanUp()
                exit(1)
            }
            var failures = 0
            @MainActor func check(_ name: String, _ passed: Bool, _ detail: String) {
                print("selftest: \(passed ? "pass" : "FAIL") · \(name) · \(detail)")
                if !passed { failures += 1 }
            }
            @MainActor func settle() async {
                try? await Task.sleep(for: .milliseconds(150))
                for _ in 0..<40 where model.fadingTo != nil {
                    try? await Task.sleep(for: .milliseconds(50))
                }
                try? await Task.sleep(for: .milliseconds(250))
            }
            let item = button.convert(button.bounds, to: nil)
            let at = NSPoint(x: item.midX, y: item.midY)

            // 1. The item: a click swaps Day and Away, Option-click goes to Night.
            check("starts in Day", model.state == .day, model.state.title)
            await click(bar, at)
            await settle()
            check("click from Day", model.state == .away && demo.displays.levels == [1: 0.5, 2: 0.5], "\(model.state.title), displays at \(demo.displays.levels.values.sorted())")
            await click(bar, at)
            await settle()
            check("click from Away", model.state == .day, model.state.title)
            await click(bar, at, modifiers: .option)
            await settle()
            check("Option-click", model.state == .night && demo.keyboard.level == 0.1, "\(model.state.title), keyboard at \(demo.keyboard.level)")
            await click(bar, at)
            await settle()
            check("click from Night", model.state == .day, model.state.title)

            // 2. Right-click opens the panel and a second one closes it, as does
            // a plain click, which then leaves the mode alone. Control-click opens it too.
            @MainActor func open() -> String { panel.isVisible ? "open" : "closed" }
            await click(bar, at, right: true)
            try? await Task.sleep(for: .milliseconds(500))
            check("right-click opens the panel", panel.isVisible, open())
            await click(bar, at, right: true)
            try? await Task.sleep(for: .milliseconds(500))
            check("a second right-click closes it", !panel.isVisible, open())
            await click(bar, at, modifiers: .control)
            try? await Task.sleep(for: .milliseconds(500))
            check("Control-click opens the panel", panel.isVisible, open())
            await click(bar, at)
            await settle()
            check("a click with the panel open only closes it", !panel.isVisible && model.state == .day, "\(open()), \(model.state.title)")
            await click(bar, at, right: true)
            try? await Task.sleep(for: .milliseconds(500))
            guard let window = NSApp.windows.first(where: { $0.isVisible && $0 !== bar && $0 is FloatingPanel }) as? FloatingPanel else {
                print("selftest: FAIL · No visible panel.")
                Demo.cleanUp()
                exit(1)
            }
            check("panel size", window.frame.width == PanelMetrics.width, "\(Int(window.frame.width)) × \(Int(window.frame.height)) pt")

            // Probe the actual row centres, independent of the current text metrics.
            @MainActor func fromTop(_ x: CGFloat, _ y: CGFloat) -> NSPoint { NSPoint(x: x, y: window.frame.height - y) }
            let sliderLeft = PanelMetrics.inset
            let sliderWidth = PanelMetrics.width - 2 * sliderLeft
            let screens = PanelMetrics.inset + PanelMetrics.trackHeight / 2
            let keyboard = screens + PanelMetrics.trackHeight + PanelMetrics.trackGap
            let firstRow = keyboard + PanelMetrics.trackHeight / 2 + 6 + PanelMetrics.headerHeight + PanelMetrics.rowGap
            @MainActor func row(_ index: Int) -> NSPoint {
                fromTop(150, firstRow + CGFloat(index) * (PanelMetrics.rowHeight + PanelMetrics.rowGap) + PanelMetrics.rowHeight / 2)
            }

            // 3. A click on a row fades to that mode.
            await click(window, row(2))
            await settle()
            check("click the Night row", model.state == .night && demo.displays.levels == [1: 0.2, 2: 0.2], "\(model.state.title), displays at \(demo.displays.levels.values.sorted())")

            // 4. With a mode on, a slider sets that mode and the brightness.
            await click(window, fromTop(sliderLeft + sliderWidth * 0.25, screens))
            await settle()
            check(
                "drag Screens in Night", abs(model.preset(for: .night).screen - 0.25) < 0.01 && model.state == .night,
                "Night’s screens are \(Int((model.preset(for: .night).screen * 100).rounded()))%, \(model.state.title) is on"
            )

            let percentage = fromTop(sliderLeft + sliderWidth - 23, screens)
            await click(window, percentage)
            await settle()
            let unchanged = model.preset(for: .night).screen
            check("click the percentage", abs(unchanged - 0.25) < 0.001, "Night stayed at \(unchanged)")
            await drag(window, from: percentage, by: -20)
            await settle()
            let fine = model.preset(for: .night).screen
            check("fine adjustment", abs(fine - 0.20) < 0.001 && model.state == .night, "20 pt left from 25% gave \(fine)")

            // 5. With no mode on, a slider sets the brightness and no mode.
            await demo.show(BrightnessPreset(screen: 0.72, keyboard: 0.35))
            check("brightness keys leave every mode", model.state == .custom, model.state.title)
            let before = model.presets
            await click(window, fromTop(sliderLeft + sliderWidth * 0.6, keyboard))
            await settle()
            check(
                "drag Keyboard with no mode on", abs(demo.keyboard.level - 0.6) < 0.01 && model.state == .custom && model.presets == before,
                "keyboard at \(demo.keyboard.level), \(model.state.title), modes unchanged: \(model.presets == before)"
            )

            await drag(window, from: fromTop(sliderLeft + sliderWidth / 2, keyboard), by: 12, modifiers: .option)
            await settle()
            check("Option-drag Keyboard", abs(demo.keyboard.level - 0.63) < 0.001 && model.presets == before,
                  "12 pt right from 60% gave \(demo.keyboard.level)")

            // 6. With no mode on, a click goes to whichever of Day and Away is the
            // bigger change: Day, from screens at 72% and keys at 63%. The first
            // click here only closes the panel.
            await click(bar, at)
            await settle()
            await click(bar, at)
            await settle()
            check("click with no mode on", model.state == .day && !panel.isVisible, "\(model.state.title), panel \(open())")

            panel.close()
            panel.show(below: nil)
            try? await Task.sleep(for: .milliseconds(220))
            let corner = NSScreen.main?.visibleFrame
            let atCorner = corner.map { abs(window.frame.maxX - ($0.maxX - 8)) <= 1 && abs(window.frame.maxY - ($0.maxY - 6)) <= 1 }
            check("hidden item fallback", panel.isVisible && atCorner == true, "\(window.frame)")
            let originalFrame = window.frame
            await modifiers(.command, in: window)
            check("holding Command reveals shortcuts", window.shortcuts.isShowing && !window.shortcuts.pinned, "\(window.frame)")
            await modifiers([.command, .shift], in: window)
            check("other modifiers hide the hints", !window.shortcuts.isShowing, "\(window.frame)")
            await modifiers([], in: window)
            // The keyboard button is just to the left of Quit in the footer.
            await click(window, NSPoint(x: PanelMetrics.width - 66, y: 21))
            await modifiers(.command, in: window)
            await modifiers([], in: window)
            check("pinned hints survive release without resizing", window.shortcuts.pinned && window.frame == originalFrame, "\(window.frame)")
            await command("2", code: 19, in: window)
            await settle()
            check("Command-2 selects Away", model.state == .away, model.state.title)
            await command("w", code: 13, in: window)
            check("Command-W closes only the panel", !panel.isVisible, "panel visible: \(panel.isVisible)")
            panel.close()
            panel.dismissesForOutsideActivity = true
            _ = NSApp.delegate?.applicationShouldHandleReopen?(NSApp, hasVisibleWindows: false)
            check("reopening clears shortcuts", !window.shortcuts.pinned, "pinned: \(window.shortcuts.pinned)")
            check("reopen shows the panel", panel.isVisible, "\(window.frame)")
            NotificationCenter.default.post(name: NSApplication.didResignActiveNotification, object: NSApp)
            check("outside activity dismisses", !panel.isVisible, "panel visible: \(panel.isVisible)")

            print("selftest: \(failures == 0 ? "all checks passed" : "\(failures) check(s) FAILED")")
            Demo.cleanUp()
            exit(failures == 0 ? 0 : 1)
        }
    }

    // MARK: Synthetic input

    private static func modifiers(_ flags: NSEvent.ModifierFlags, in window: NSWindow) async {
        if let event = NSEvent.keyEvent(
            with: .flagsChanged, location: .zero, modifierFlags: flags,
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
            characters: "", charactersIgnoringModifiers: "", isARepeat: false, keyCode: 55
        ) { NSApp.postEvent(event, atStart: false) }
        try? await Task.sleep(for: .milliseconds(100))
    }

    private static func command(_ key: String, code: UInt16, in window: NSWindow) async {
        if let event = NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: .command,
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
            characters: key, charactersIgnoringModifiers: key, isARepeat: false, keyCode: code
        ) { NSApp.postEvent(event, atStart: false) }
        try? await Task.sleep(for: .milliseconds(100))
    }

    private static func post(_ type: NSEvent.EventType, _ window: NSWindow, _ point: NSPoint, _ modifiers: NSEvent.ModifierFlags) async {
        let isUp = type == .leftMouseUp || type == .rightMouseUp
        if let event = NSEvent.mouseEvent(
            with: type, location: point, modifierFlags: modifiers,
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
            eventNumber: 0, clickCount: 1, pressure: isUp ? 0 : 1
        ) { NSApp.postEvent(event, atStart: false) }
        try? await Task.sleep(for: .milliseconds(30))
    }

    private static func drag(_ window: NSWindow, from start: NSPoint, by dx: CGFloat, modifiers: NSEvent.ModifierFlags = []) async {
        await post(.leftMouseDown, window, start, modifiers)
        for step in 1...4 {
            await post(.leftMouseDragged, window, NSPoint(x: start.x + dx * CGFloat(step) / 4, y: start.y), modifiers)
        }
        await post(.leftMouseUp, window, NSPoint(x: start.x + dx, y: start.y), modifiers)
    }

    /// `point` is in the window's own coordinates.
    private static func click(_ window: NSWindow, _ point: NSPoint, right: Bool = false, modifiers: NSEvent.ModifierFlags = []) async {
        await post(right ? .rightMouseDown : .leftMouseDown, window, point, modifiers)
        await post(right ? .rightMouseUp : .leftMouseUp, window, point, modifiers)
    }
}
