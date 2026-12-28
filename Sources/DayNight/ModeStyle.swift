import AppKit
import DayNightCore
import SwiftUI

extension Mode {
    var title: String {
        switch self {
        case .day: "Day"
        case .away: "Away"
        case .night: "Night"
        }
    }

    var symbolName: String {
        switch self {
        case .day: "sun.max.fill"
        case .away: "figure.walk"
        case .night: "moon.fill"
        }
    }

    /// The icon’s sun and night sky, with a violet midpoint for Away.
    /// The badge needs to hold a white symbol, the check to read on glass.
    var tint: Color {
        switch self {
        case .day: Color(light: (202, 79, 16), dark: (237, 117, 44))
        case .away: Color(light: (140, 78, 181), dark: (173, 106, 219))
        case .night: Color(light: (61, 75, 172), dark: (115, 132, 241))
        }
    }
}

private extension Color {
    /// An opaque colour with its own value for each appearance, as 0–255 sRGB.
    init(light: (Double, Double, Double), dark: (Double, Double, Double)) {
        self.init(nsColor: NSColor(name: nil) { appearance in
            let rgb = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: rgb.0 / 255, green: rgb.1 / 255, blue: rgb.2 / 255, alpha: 1)
        })
    }
}

extension BrightnessState {
    /// "No mode" is what the panel and the README call the brightness
    /// matching none of the three.
    var title: String { mode?.title ?? "No mode" }
}
