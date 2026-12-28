import AppKit
import SwiftUI

/// Keep the hosting view at its natural height. Only the glass and its
/// viewport stop at the Dock, so the last controls are always reachable.
@MainActor
final class PanelViewport: NSScrollView {
    init() {
        super.init(frame: .zero)
        drawsBackground = false
        borderType = .noBorder
        scrollerStyle = .overlay
        verticalScrollElasticity = .none
        horizontalScrollElasticity = .none
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    /// SwiftUI can move keyboard focus below the fold without scrolling its AppKit host.
    func revealFocus(_ view: NSView) {
        guard hasVerticalScroller, let documentView, view.isDescendant(of: documentView) else { return }
        let row = documentView.convert(view.bounds, from: view).insetBy(dx: 0, dy: -6)
        guard row.height < contentSize.height else { return }
        documentView.scrollToVisible(row)
    }

    /// Called again as the content changes, even when the window is already
    /// at its height limit. Keep the current scroll position between updates.
    func fit(_ size: NSSize, below anchor: NSRect, in visible: NSRect) -> NSRect {
        let margin: CGFloat = 8
        let top = min(anchor.minY, visible.maxY) - 6
        let height = min(size.height, max(0, top - visible.minY - margin))
        let scrolls = height < size.height
        if hasVerticalScroller != scrolls { hasVerticalScroller = scrolls }
        if documentView?.frame.size != size { documentView?.setFrameSize(size) }

        // If macOS uses a permanent scroll bar, leave the text its full width.
        let width = Self.frameSize(
            forContentSize: size, horizontalScrollerClass: nil,
            verticalScrollerClass: scrolls ? NSScroller.self : nil,
            borderType: .noBorder, controlSize: .regular, scrollerStyle: scrollerStyle
        ).width
        let x = min(max((anchor.midX - width / 2).rounded(), visible.minX + margin), visible.maxX - margin - width)
        return NSRect(x: x, y: top - height, width: width, height: height)
    }
}

/// Reopening from Spotlight must work even when macOS has no room for the item.
@MainActor
struct PanelAnchor {
    let rect: NSRect
    let screen: NSScreen

    static func menuBar(_ button: NSStatusBarButton?) -> Self? {
        guard let button, let window = button.window, let screen = window.screen,
              inMenuBar(window.frame, on: screen.frame, above: screen.visibleFrame),
              !button.bounds.isEmpty else { return nil }
        return Self(rect: window.convertToScreen(button.convert(button.bounds, to: nil)), screen: screen)
    }

    static func topRight() -> Self? {
        guard let screen = NSScreen.main ?? NSScreen.screens.first else { return nil }
        let visible = screen.visibleFrame
        return Self(rect: NSRect(x: visible.maxX, y: visible.maxY, width: 0, height: 0), screen: screen)
    }

    static func inMenuBar(_ item: NSRect, on screen: NSRect, above visible: NSRect) -> Bool {
        !item.isEmpty && item.intersects(screen) && item.maxY >= visible.maxY
    }
}

/// A scroll document has an explicit frame. Measure the panel before that
/// frame can stretch or compress it, including while setup rows disappear.
struct MeasuredPanel<Content: View>: View {
    var content: Content
    var onResize: (@MainActor () -> Void)?

    var body: some View {
        content
            .fixedSize()
            .onGeometryChange(for: CGSize.self) { $0.size } action: { _ in
                // Let SwiftUI finish layout before resizing its window.
                guard let onResize else { return }
                Task { @MainActor in onResize() }
            }
    }
}
