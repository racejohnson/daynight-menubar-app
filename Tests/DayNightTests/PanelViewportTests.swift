import AppKit
import SwiftUI
import Testing
@testable import DayNight

@MainActor
struct PanelViewportTests {
    private let visible = NSRect(x: -1280, y: 40, width: 1280, height: 640)
    private let anchor = NSRect(x: -412, y: 680, width: 24, height: 24)

    @Test func reopensAtTheCornerWhenTheItemHasNoPlace() {
        let screen = NSRect(x: -1280, y: 0, width: 1280, height: 704)
        #expect(PanelAnchor.inMenuBar(anchor, on: screen, above: visible))
        #expect(!PanelAnchor.inMenuBar(.zero, on: screen, above: visible))
        #expect(!PanelAnchor.inMenuBar(anchor.offsetBy(dx: 1280, dy: 0), on: screen, above: visible))
        #expect(!PanelAnchor.inMenuBar(anchor.offsetBy(dx: 0, dy: -100), on: screen, above: visible))
        #expect(PanelAnchor.menuBar(nil) == nil)
        let corner = NSRect(x: visible.maxX, y: visible.maxY, width: 0, height: 0)
        let panel = PanelViewport().fit(NSSize(width: 312, height: 320), below: corner, in: visible)
        #expect(panel.maxX == visible.maxX - 8)
        #expect(panel.maxY == visible.maxY - 6)
    }

    @Test func centresBelowItemOnAnotherDisplay() {
        let viewport = PanelViewport()
        let size = NSSize(width: 312, height: 320)
        let panel = viewport.fit(size, below: anchor, in: visible)
        #expect(panel == NSRect(x: -556, y: 354, width: 312, height: 320))
        #expect(!viewport.hasVerticalScroller)
    }

    @Test func keepsBothEdgesInsideTheVisibleScreen() {
        let viewport = PanelViewport()
        let size = NSSize(width: 312, height: 320)
        for x in [visible.minX, visible.maxX] {
            let item = NSRect(x: x, y: 700, width: 0, height: 0)
            let panel = viewport.fit(size, below: item, in: visible)
            #expect(visible.insetBy(dx: 8, dy: 0).contains(panel))
            #expect(panel.maxY == visible.maxY - 6)
        }
    }

    @Test func refitsWhenContentChangesInsideAnExplicitDocumentFrame() async {
        let viewport = PanelViewport()
        let document = NSHostingView(rootView: MeasuredPanel(content: Color.clear.frame(width: 312, height: 335)))
        document.sizingOptions = [.intrinsicContentSize]
        viewport.documentView = document
        let window = NSWindow(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = viewport
        let anchor = anchor, visible = visible
        document.rootView.onResize = { [weak document, weak window, weak viewport] in
            guard let document, let window, let viewport else { return }
            window.setFrame(viewport.fit(document.fittingSize, below: anchor, in: visible), display: false)
        }
        window.setFrame(viewport.fit(document.fittingSize, below: anchor, in: visible), display: false)
        let top = window.frame.maxY
        for height: CGFloat in [210, 980, 725, 335] {
            document.rootView.content = Color.clear.frame(width: 312, height: height)
            // Drive an offscreen layout pass without ordering a window onto the desktop.
            for _ in 0..<10 where document.frame.height != height {
                document.layoutSubtreeIfNeeded()
                await Task.yield()
            }
            #expect(document.frame.height == height)
            #expect(window.frame.maxY == top)
            #expect(window.frame.height == min(height, top - visible.minY - 8))
            #expect(viewport.hasVerticalScroller == (height > window.frame.height))
        }
    }

    @Test func keyboardFocusScrollsInBothDirections() {
        let viewport = PanelViewport()
        let document = NSView(frame: NSRect(x: 0, y: 0, width: 312, height: 980))
        viewport.documentView = document
        viewport.frame = viewport.fit(document.frame.size, below: anchor, in: visible)
        viewport.layoutSubtreeIfNeeded()
        let row = NSView()
        document.addSubview(row)
        for y: CGFloat in [12, 920, 12] {
            row.frame = NSRect(x: 10, y: y, width: 292, height: 40)
            viewport.revealFocus(row)
            #expect(viewport.documentVisibleRect.contains(row.frame.insetBy(dx: 0, dy: -6)))
        }
    }

    @Test func tallContentRemainsReachableAndShrinksBack() {
        let viewport = PanelViewport()
        let document = NSHostingView(rootView: Color.clear.frame(width: 312, height: 980))
        viewport.documentView = document
        let frame = viewport.fit(document.fittingSize, below: anchor, in: visible)
        viewport.frame = frame
        viewport.layoutSubtreeIfNeeded()
        #expect(viewport.hasVerticalScroller)
        #expect(frame.minY == visible.minY + 8)
        #expect(viewport.contentSize.width == 312)
        #expect(document.frame.height == 980)
        document.scroll(NSPoint(x: 0, y: 980 - frame.height))
        #expect(viewport.documentVisibleRect.maxY == 980)

        document.rootView = Color.clear.frame(width: 312, height: 260)
        viewport.frame = viewport.fit(document.fittingSize, below: anchor, in: visible)
        viewport.layoutSubtreeIfNeeded()
        #expect(!viewport.hasVerticalScroller)
        #expect(viewport.documentVisibleRect == NSRect(x: 0, y: 0, width: 312, height: 260))
    }
}
