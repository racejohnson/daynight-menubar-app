import CoreGraphics
import Testing
@testable import DayNight

@MainActor
struct LevelScaleTests {
    @Test func fineDragStartsAtTheExistingLevelEvenAtTheFarEdge() {
        let fine = LevelAdjustment.fine(start: 0.53)
        #expect(fine.value(at: 280, delta: 0, width: 292) == 0.53)
        #expect(fine.value(at: 284, delta: 4, width: 292) == 0.54)
        #expect(fine.value(at: 4, delta: -4, width: 292) == 0.52)
        #expect(fine.value(at: 0, delta: -400, width: 292) == 0)
        #expect(fine.value(at: 320, delta: 400, width: 292) == 1)
    }

    @Test func draggingTracksTheThumbAndClampsAtBothEnds() {
        let width = PanelMetrics.width - 2 * PanelMetrics.inset
        let inset = PanelMetrics.trackInset
        for mark in 0...16 {
            let fraction = Double(mark) / 16
            let x = inset + fraction * (width - 2 * inset)
            #expect(LevelAdjustment.absolute.value(at: x, delta: 0, width: width) == fraction)
        }
        #expect(LevelAdjustment.absolute.value(at: -100, delta: 0, width: width) == 0)
        #expect(LevelAdjustment.absolute.value(at: width + 100, delta: 0, width: width) == 1)
        #expect(LevelAdjustment.absolute.value(at: .nan, delta: 0, width: width) == nil)
        #expect(LevelAdjustment.absolute.value(at: 5, delta: 0, width: 0) == nil)
    }
}
