import AppKit
import SwiftUI

/// A single label spans the filled and empty parts of the bar. Both surfaces
/// stay on the same side of the label's contrast range, even in dark mode.
struct LevelControl<Label: View, Readout: View>: View {
    let level: Double?
    let tint: Color
    let change: (Double) -> Void
    var finish: () -> Void = {}
    @ViewBuilder let label: Label
    @ViewBuilder let readout: Readout

    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var barSpace
    @State private var valueArea = CGRect.zero
    @State private var hovering = false
    @State private var overValue = false
    @GestureState private var dragging = false
    @State private var adjustment: LevelAdjustment?

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let available = level != nil
            let active = available && (hovering || dragging)
            let precision = available && (adjustment?.isFine ?? overValue)
            let bar = Capsule(style: .circular)
            let feedback: Animation? = reduceMotion ? nil : .easeOut(duration: 0.12)

            ZStack(alignment: .leading) {
                bar.fill(.primary.opacity(available ? (scheme == .dark ? 0.08 : 0.145) : 0.055))
                if let level {
                    let fraction = min(1, max(0, level))
                    fill(width: width * fraction)
                    guides(width: width, level: fraction)
                        .opacity(active || contrast == .increased ? 1 : 0)
                        .animation(feedback, value: active)
                }
                HStack(spacing: 1) {
                    HStack(spacing: 7) { label }
                    readout
                        .font(.system(size: 12, weight: .semibold).monospacedDigit())
                        .fixedSize()
                        .padding(.horizontal, 6)
                        .frame(height: 24)
                        .background {
                            Capsule().fill(.black.opacity(precision ? (scheme == .dark ? 0.18 : 0.08) : 0))
                                .animation(feedback, value: precision)
                        }
                        // The target follows the digits, leaving the rest of the bar clickable.
                        .onGeometryChange(for: CGRect.self) { [barSpace] proxy in
                            proxy.frame(in: .named(barSpace))
                        } action: {
                            valueArea = $0
                        }
                }
                .foregroundStyle(scheme == .dark ? Color.white : Color.black.opacity(0.86))
                .padding(.leading, 8)
                .padding(.trailing, 7)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .coordinateSpace(name: barSpace)
            .clipShape(bar)
            .overlay {
                bar.strokeBorder(.primary.opacity(contrast == .increased ? 0.6 : active ? 0.24 : 0.12),
                                 lineWidth: contrast == .increased ? 1 : 0.5)
                    .animation(feedback, value: active)
            }
            .contentShape(bar)
            .onContinuousHover { phase in
                switch phase {
                case .active(let point):
                    hovering = true
                    overValue = valueArea.contains(point)
                case .ended:
                    hovering = false
                    overValue = false
                }
            }
            .gesture(DragGesture(minimumDistance: 0)
                .updating($dragging) { _, state, _ in state = true }
                .onChanged { drag in
                    guard let level else { return }
                    if adjustment == nil {
                        let flags = NSApp.currentEvent?.modifierFlags ?? NSEvent.modifierFlags
                        adjustment = LevelAdjustment(start: level, point: drag.startLocation,
                                                     valueArea: valueArea, option: flags.contains(.option))
                    }
                    guard let fraction = adjustment?.value(at: drag.location.x, delta: drag.translation.width, width: width),
                          fraction != level else { return }
                    change(fraction)
                }
                .onEnded { _ in endAdjustment() })
            .onChange(of: dragging) { _, active in
                // A cancelled drag may have no onEnded callback.
                if !active { endAdjustment() }
            }
        }
        .frame(height: PanelMetrics.trackHeight)
    }

    /// A slightly rounded moving edge leaves a precise endpoint. Clipping the
    /// fill to the outer capsule keeps 0% empty and 100% flush at both ends.
    private func fill(width: CGFloat) -> some View {
        let shape = UnevenRoundedRectangle(bottomTrailingRadius: 5, topTrailingRadius: 5)
        let dark = scheme == .dark
        return shape.fill(dark ? Color(white: 0.27) : Color.white.opacity(0.98))
            .overlay(shape.fill(tint.opacity(dark ? 0.36 : 0.035)))
            .overlay(shape.fill(.linearGradient(colors: [.white.opacity(0.06), .clear, .black.opacity(0.018)],
                                                startPoint: .top, endPoint: .bottom)))
            .frame(width: width)
            .shadow(color: .black.opacity(0.10), radius: 1, y: 0.5)
    }

    /// Tick marks stay outside the label, including when a name is very long.
    private func guides(width: CGFloat, level: Double) -> some View {
        ZStack(alignment: .bottomLeading) {
            ForEach(1...3, id: \.self) { quarter in
                Circle()
                    .fill(.primary.opacity(0.38))
                    .frame(width: 2, height: 2)
                    .offset(x: width * CGFloat(quarter) / 4 - 1, y: -4)
            }
            VStack(spacing: 0) {
                Capsule().frame(height: 5)
                Spacer()
                Capsule().frame(height: 5)
            }
            .foregroundStyle(scheme == .dark || contrast == .increased ? Color.primary : tint)
            .frame(width: 2)
            .padding(.vertical, 2)
            .offset(x: width * level - 1)
        }
    }

    private func endAdjustment() {
        guard adjustment != nil else { return }
        adjustment = nil
        finish()
    }
}

enum LevelAdjustment: Equatable {
    case absolute
    case fine(start: Double)

    /// The percentage is a small relative control inside the full-width bar.
    /// Leave the far edge free so a click can still set exactly 100%.
    init(start: Double, point: CGPoint, valueArea: CGRect, option: Bool) {
        self = option || valueArea.contains(point) ? .fine(start: start) : .absolute
    }

    var isFine: Bool {
        if case .fine = self { return true }
        return false
    }

    func value(at x: CGFloat, delta: CGFloat, width: CGFloat) -> Double? {
        guard width > 0, width.isFinite, x.isFinite, delta.isFinite else { return nil }
        let fraction = switch self {
        case .absolute: x / width
        // Four points of motion per percentage point, wherever the drag began.
        case .fine(let start): start + delta / 400
        }
        guard fraction.isFinite else { return nil }
        return min(1, max(0, fraction))
    }
}
