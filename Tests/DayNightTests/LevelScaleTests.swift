import CoreGraphics
import Testing
@testable import DayNight

@MainActor
struct LevelScaleTests {
    @Test func barAndPercentageShareOneSurface() {
        let size = CGSize(width: PanelMetrics.width - 2 * PanelMetrics.inset, height: PanelMetrics.trackHeight)
        let area = CGRect(x: size.width - 45, y: 6, width: 38, height: 24)
        func gesture(_ x: CGFloat, y: CGFloat = 18, option: Bool = false) -> LevelAdjustment {
            LevelAdjustment(start: 0.42, point: CGPoint(x: x, y: y), valueArea: area, option: option)
        }
        #expect(gesture(size.width / 2) == .absolute)
        #expect(gesture(size.width / 2, option: true) == .fine(start: 0.42))
        #expect(gesture(size.width - 50) == .absolute)
        #expect(gesture(size.width - 24) == .fine(start: 0.42))
        #expect(gesture(size.width - 24, y: 3) == .absolute)
        #expect(gesture(size.width - 1) == .absolute)
        #expect(gesture(size.width - 24).value(at: 120, delta: -20, width: size.width) == 0.37)
    }

    @Test func fineDragStartsAtTheExistingLevelEvenAtTheFarEdge() {
        let fine = LevelAdjustment.fine(start: 0.53)
        #expect(fine.value(at: 280, delta: 0, width: 292) == 0.53)
        #expect(fine.value(at: 284, delta: 4, width: 292) == 0.54)
        #expect(fine.value(at: 4, delta: -4, width: 292) == 0.52)
        #expect(fine.value(at: 0, delta: -400, width: 292) == 0)
        #expect(fine.value(at: 320, delta: 400, width: 292) == 1)
        #expect(LevelAdjustment.fine(start: .nan).value(at: 100, delta: 0, width: 292) == nil)
    }

    @Test func absolutePositionMatchesTheFillAndClampsAtBothEnds() {
        let width = PanelMetrics.width - 2 * PanelMetrics.inset
        for mark in 0...16 {
            let fraction = Double(mark) / 16
            let x = fraction * width
            #expect(LevelAdjustment.absolute.value(at: x, delta: 0, width: width) == fraction)
        }
        #expect(LevelAdjustment.absolute.value(at: -100, delta: 0, width: width) == 0)
        #expect(LevelAdjustment.absolute.value(at: width + 100, delta: 0, width: width) == 1)
        #expect(LevelAdjustment.absolute.value(at: .nan, delta: 0, width: width) == nil)
        #expect(LevelAdjustment.absolute.value(at: 5, delta: 0, width: 0) == nil)
    }
}
