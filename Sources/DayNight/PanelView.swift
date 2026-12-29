import AppKit
import DayNightCore
import SwiftUI

/// The panel: the two levels, the three modes, open at login and a quiet
/// footer. Laid out as Audio Priority's panel is, so the two read as a pair.
struct PanelView: View {
    let model: AppModel

    var shortcuts = PanelShortcuts()

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let problem = model.problem { PanelNote(text: problem).padding(.bottom, 8) }

            VStack(spacing: 8) {
                LevelSlider(model: model, channel: .screens)
                LevelSlider(model: model, channel: .keyboard)
            }
            .padding(.bottom, 6)

            VStack(spacing: PanelMetrics.rowGap) {
                HStack(spacing: 8) {
                    Text(model.displayedState.mode.map { "Sliders edit \($0.title)" } ?? "Custom levels")
                        .font(.system(size: 12, weight: .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.92)
                    Spacer(minLength: 2)
                    Text("Screens").frame(width: 56)
                    Text("Keyboard").frame(width: 56)
                    Color.clear.frame(width: 16, height: 1)
                }
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.primary.opacity(0.75))
                .padding(.horizontal, PanelMetrics.inset)
                .frame(minHeight: PanelMetrics.headerHeight)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                ForEach(Array(Mode.allCases.enumerated()), id: \.element) { index, mode in
                    ModeRow(mode: mode, model: model, shortcut: index + 1)
                }
            }
            Rule()

            LaunchAtLoginRow(launchAtLogin: model.launchAtLogin)
                .padding(.horizontal, PanelMetrics.inset)
                .padding(.vertical, 2)

            Rule()
            PanelFooter(appName: "DayNight") { Text(model.hardwareSummary) }
        }
        .padding(PanelMetrics.inset)
        .frame(width: PanelMetrics.width)
        // The panel takes key focus without activating the app; without this its
        // controls would draw in the inactive (grey) style.
        .environment(\.controlActiveState, .key)
        .environment(shortcuts)
        // A nonactivating window must accept the first click on a row or switch.
        .allowsWindowActivationEvents(true)
    }
}

private struct LaunchAtLoginRow: View {
    let launchAtLogin: LaunchAtLogin

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            SwitchRow(title: "Open at Login", isOn: Binding(get: { launchAtLogin.isEnabled }, set: launchAtLogin.setEnabled))
            if let issue = launchAtLogin.issue {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(issue.message)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    if issue == .needsApproval {
                        Button("Open Login Items", action: launchAtLogin.openLoginItems)
                            .buttonStyle(.link)
                    }
                }
                .font(.system(size: 11))
            }
        }
    }
}

// MARK: Level slider

/// A Control Center–style slider for the screens or the keyboard light. It
/// shows the mode that is on and sets it as it is dragged; with no mode on it
/// shows the brightness as it is and sets that, changing no mode.
private struct LevelSlider: View {
    enum Channel {
        case screens, keyboard
    }

    let model: AppModel
    let channel: Channel

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var value: Double { channel == .screens ? model.levels.screen : model.levels.keyboard }
    private var canSet: Bool { channel == .screens ? model.canSetScreen : model.canSetKeyboard }
    /// The hardware this slider sets is missing. With a mode on, the level is
    /// still kept for when it is back.
    private var isMissing: Bool { channel == .screens ? model.displayCount == 0 : !model.hasKeyboard }
    private var title: String { channel == .screens ? "Screens" : "Keyboard" }

    /// What a change does, for VoiceOver: the heading says it, but comes after the sliders.
    private var spokenHint: String {
        let effect = model.displayedState.mode.map { "Sets \($0.title)’s level." } ?? "Sets the brightness. No mode changes."
        return note.isEmpty ? effect : "\(effect) \(note)"
    }

    private var note: String {
        guard isMissing else { return "" }
        let missing = channel == .screens ? "No display DayNight can set is connected." : "No keyboard backlight is connected."
        return canSet ? "\(missing) The level is saved for later." : missing
    }

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width * (canSet ? value : 0)
            ZStack(alignment: .leading) {
                // With nothing to set, a fainter, empty track.
                Capsule().fill(.primary.opacity(canSet ? 0.115 : 0.05))
                // The label is drawn twice, each copy clipped to its own side of
                // the edge, so the text stays readable across it and neither
                // copy shows through the other.
                label
                    .foregroundStyle(isMissing ? .secondary : .primary)
                    .mask(alignment: .trailing) { Rectangle().frame(width: max(geometry.size.width - width, 0)) }
                // White in both appearances, as in Control Center. A plain
                // colour, because `.primary` goes grey on glass. Grey when the
                // hardware is missing and the level is only being kept.
                Rectangle()
                    .fill(isMissing ? AnyShapeStyle(.primary.opacity(0.11)) : AnyShapeStyle(Color.white.opacity(0.92)))
                    .frame(width: width)
                label
                    .foregroundStyle(isMissing ? AnyShapeStyle(.secondary) : AnyShapeStyle(Color.black))
                    .mask(alignment: .leading) { Rectangle().frame(width: width) }
            }
            .clipShape(Capsule())
            .overlay(Capsule(style: .circular).strokeBorder(.primary.opacity(0.1), lineWidth: 0.5))
            .contentShape(Capsule())
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { drag in
                    guard canSet, geometry.size.width > 0 else { return }
                    set(min(max(drag.location.x / geometry.size.width, 0), 1))
                }
                .onEnded { _ in model.endLevelEdit() })
            // The fill glides when the mode changes, as the brightness fades,
            // and follows a drag exactly.
            .animation(reduceMotion ? nil : .smooth(duration: 0.6), value: model.displayedState)
        }
        .frame(height: PanelMetrics.trackHeight)
        // Focus comes from the keyboard only (Tab, with keyboard navigation
        // on), so a click leaves no focus ring behind.
        .focusable(canSet, interactions: .activate)
        .onKeyPress(keys: [.leftArrow, .rightArrow, .upArrow, .downArrow]) { press in
            guard canSet else { return .ignored }
            // A sixteenth, as the brightness keys step; Option steps by one percent.
            let step = press.modifiers.contains(.option) ? 0.01 : 1.0 / 16
            let isUp = press.key == .rightArrow || press.key == .upArrow
            set(min(max(value + (isUp ? step : -step), 0), 1))
            model.endLevelEdit()
            return .handled
        }
        .accessibilityRepresentation {
            // Each change is a whole edit, as an arrow key is: VoiceOver's
            // steps come without a start and an end.
            Slider(
                value: Binding(get: { value }, set: { level in
                    set(level)
                    model.endLevelEdit()
                }),
                in: 0...1, step: 1.0 / 16
            ) { Text(title) }
            .disabled(!canSet)
            .accessibilityValue(canSet ? "\(Int((value * 100).rounded())) percent" : "Unavailable")
            .accessibilityHint(canSet ? spokenHint : note)
        }
        .help(spokenHint)
    }

    private func set(_ level: Double) {
        channel == .screens ? model.setScreen(level) : model.setKeyboard(level)
    }

    private var label: some View {
        HStack(spacing: 8) {
            Image(systemName: channel == .screens ? "display" : "keyboard")
                .symbolRenderingMode(.monochrome)
                .font(.system(size: 12, weight: .medium))
                // As wide as a row's badge, so the glyphs and the names line up down the panel.
                .frame(width: PanelMetrics.badge)
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .lineLimit(1)
            Spacer(minLength: 4)
            if canSet {
                if isMissing {
                    Text("Saved")
                        .font(.system(size: 11))
                }
                Percent(level: value)
                    .font(.system(size: 11.5, weight: .semibold).monospacedDigit())
                    .opacity(0.8)
            } else {
                Text("Unavailable")
                    .font(.system(size: 11))
            }
        }
        .padding(.leading, 8)
        .padding(.trailing, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// A percentage that counts along with the fill beside it when a mode
/// change glides, where plain text would jump to the new number at once.
struct Percent: View, Animatable {
    var level: Double

    nonisolated var animatableData: Double {
        get { level }
        set { level = newValue }
    }

    var body: some View {
        Text(Self.label(level))
    }

    /// The slider and row must round half steps the same way (two key presses = 12.5%).
    static func label(_ value: Double) -> String {
        "\(Int((value * 100).rounded()))%"
    }
}

// MARK: Mode rows

/// Compare the presets without reading the same two channel names on every row.
private struct ModeRow: View {
    let mode: Mode
    let model: AppModel
    let shortcut: Int
    @Environment(PanelShortcuts.self) private var shortcuts

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHovering = false
    @FocusState private var isFocused: Bool

    private var isActive: Bool { model.displayedState.mode == mode }
    private var isFading: Bool { model.fadingTo == mode }

    private var detail: String {
        let preset = model.preset(for: mode)
        return "Screens \(Percent.label(preset.screen)) · Keyboard \(Percent.label(preset.keyboard))"
    }

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: mode.symbolName)
                .font(.system(size: 11, weight: .semibold))
                .symbolEffect(.pulse, options: .repeat(.continuous), isActive: isFading && !reduceMotion)
                .panelBadge(isActive ? mode.tint : nil)

            Text(mode.title)
                .font(.system(size: 13, weight: isActive ? .semibold : .medium))
            Spacer(minLength: 2)

            let preset = model.preset(for: mode)
            level(preset.screen)
            level(preset.keyboard)
            if shortcuts.isShowing, !model.hasNothingToSet {
                PanelKeycap(key: String(shortcut)).frame(width: 16)
            } else {
                SelectionMark(tint: mode.tint).opacity(isActive ? 1 : 0)
            }
        }
        .padding(.leading, 8)
        .padding(.trailing, PanelMetrics.inset)
        .panelRow(selection: isActive ? mode.tint : nil, hovered: isHovering, focused: isFocused)
        .animation(reduceMotion ? nil : .snappy(duration: 0.2), value: isActive)
        .onHover { isHovering = $0 && !model.hasNothingToSet }
        .onTapGesture {
            // A click focuses the row; let go, so its fill does not outstay the pointer.
            isFocused = false
            model.apply(mode)
        }
        .focusable(!model.hasNothingToSet)
        .focused($isFocused)
        .focusEffectDisabled()
        .onKeyPress(keys: [.return, .space]) { _ in
            model.apply(mode)
            return .handled
        }
        .accessibilityElement(children: .ignore)
        .help("\(mode.title) · \(detail)")
        .accessibilityLabel(mode.title)
        .accessibilityValue(detail)
        .accessibilityHint("Fades to \(mode.title)")
        .accessibilityAddTraits(isActive ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { model.apply(mode) }
        .disabled(model.hasNothingToSet)
    }

    private func level(_ value: Double) -> some View {
        VStack(spacing: 4) {
            Text(Percent.label(value))
                .font(.system(size: 11.5, weight: .medium).monospacedDigit())
                .foregroundStyle(.primary.opacity(isActive ? 1 : 0.78))
            Capsule()
                .fill(.primary.opacity(0.1))
                .frame(width: 44, height: 3)
                .overlay(alignment: .leading) {
                    Capsule()
                        .fill(isActive ? AnyShapeStyle(mode.tint) : AnyShapeStyle(.primary.opacity(0.4)))
                        .frame(width: 44 * value)
                }
        }
        .frame(width: 56)
    }
}
