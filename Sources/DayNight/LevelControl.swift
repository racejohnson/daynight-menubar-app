import AppKit
import SwiftUI

/// Keep the readout above the thumb. Neither a name nor a number changes
/// colour halfway through a word as a level passes behind it.
struct LevelControl<Label: View>: View {
    let level: Double?
    let tint: Color
    let change: (Double) -> Void
    var finish: () -> Void = {}
    @ViewBuilder let label: Label

    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hovering = false
    @GestureState private var dragging = false
    @State private var adjustment: LevelAdjustment?

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let track = max(0, width - 2 * PanelMetrics.trackInset)
            let active = level != nil && (hovering || dragging)
            let position = track * (level ?? 0)

            VStack(spacing: 0) {
                HStack(spacing: 7) { label }
                    .frame(height: 16)
                    .padding(.top, 6)
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(.primary.opacity(level == nil ? 0.075 : contrast == .increased ? 0.32 : 0.14))
                        .frame(height: 5)
                    if level != nil {
                        Capsule()
                            .fill(tint.gradient)
                            .frame(width: position, height: 5)
                        if active {
                            ForEach(1...3, id: \.self) { quarter in
                                let x = track * CGFloat(quarter) / 4
                                Circle()
                                    .fill(x < position ? AnyShapeStyle(Color.white.opacity(0.75)) : AnyShapeStyle(.primary.opacity(0.45)))
                                    .frame(width: 2, height: 2)
                                    .offset(x: x - 1)
                            }
                        }
                        Circle()
                            .fill(.white)
                            .overlay(Circle().strokeBorder(.black.opacity(contrast == .increased ? 0.65 : 0.15), lineWidth: 0.5))
                            .shadow(color: .black.opacity(0.22), radius: 1.5, y: 0.8)
                            .frame(width: 12, height: 12)
                            .scaleEffect(active ? 1.25 : 1)
                            .animation(reduceMotion ? nil : .snappy(duration: 0.16), value: active)
                            .offset(x: position - 6)
                    }
                }
                .frame(width: track, height: 18, alignment: .leading)
            }
            .padding(.horizontal, PanelMetrics.trackInset)
            .frame(width: width, height: PanelMetrics.trackHeight, alignment: .top)
            .contentShape(Rectangle())
            .onHover { hovering = $0 }
            .gesture(DragGesture(minimumDistance: 0)
                .updating($dragging) { _, state, _ in state = true }
                .onChanged { drag in
                    guard let level else { return }
                    // Capture the starting value once. A click on a label or
                    // percentage must never jump straight to minimum or maximum.
                    if adjustment == nil {
                        let fine = NSEvent.modifierFlags.contains(.option) || drag.startLocation.y < 21
                        adjustment = fine ? .fine(start: level) : .absolute
                    }
                    guard let fraction = adjustment?.value(at: drag.location.x, delta: drag.translation.width, width: width),
                          fraction != level else { return }
                    change(fraction)
                }
                .onEnded { _ in endAdjustment() })
            .onChange(of: dragging) { _, active in
                // The gesture can be cancelled without an onEnded callback.
                if !active { endAdjustment() }
            }
        }
        .frame(height: PanelMetrics.trackHeight)
    }

    private func endAdjustment() {
        guard adjustment != nil else { return }
        adjustment = nil
        finish()
    }
}

enum LevelAdjustment {
    case absolute
    case fine(start: Double)

    func value(at x: CGFloat, delta: CGFloat, width: CGFloat) -> Double? {
        let span = width - 2 * PanelMetrics.trackInset
        guard span > 0, span.isFinite, x.isFinite, delta.isFinite else { return nil }
        let fraction = switch self {
        case .absolute: (x - PanelMetrics.trackInset) / span
        // Four points of motion per percentage point, wherever the drag began.
        case .fine(let start): start + delta / 400
        }
        return min(1, max(0, fraction))
    }
}

extension View {
    func levelGroup() -> some View {
        let shape = RoundedRectangle(cornerRadius: 15, style: .continuous)
        return background(.primary.opacity(0.044), in: shape)
            .overlay(shape.strokeBorder(.primary.opacity(0.075), lineWidth: 0.5).allowsHitTesting(false))
    }
}
