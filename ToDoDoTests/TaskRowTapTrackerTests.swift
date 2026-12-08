import CoreGraphics
import Testing
@testable import ToDoDo

struct TaskRowTapTrackerTests {
    @Test func 첫_클릭은_즉시_선택을_반환한다() {
        var tracker = TaskRowTapTracker()

        let action = tracker.registerTap(at: CGPoint(x: 40, y: 20), timestamp: 10.0, doubleClickInterval: 0.5)

        #expect(action == .select)
    }

    @Test func 더블클릭_간격_안의_가까운_두_번째_클릭은_편집을_연다() {
        var tracker = TaskRowTapTracker()

        #expect(tracker.registerTap(at: CGPoint(x: 40, y: 20), timestamp: 10.0, doubleClickInterval: 0.5) == .select)
        #expect(tracker.registerTap(at: CGPoint(x: 44, y: 22), timestamp: 10.25, doubleClickInterval: 0.5) == .expand)
        #expect(tracker.registerTap(at: CGPoint(x: 44, y: 22), timestamp: 10.35, doubleClickInterval: 0.5) == .select)
    }

    @Test func 더블클릭_간격을_넘긴_클릭은_선택을_반환한다() {
        var tracker = TaskRowTapTracker()

        #expect(tracker.registerTap(at: CGPoint(x: 40, y: 20), timestamp: 10.0, doubleClickInterval: 0.5) == .select)
        #expect(tracker.registerTap(at: CGPoint(x: 40, y: 20), timestamp: 10.6, doubleClickInterval: 0.5) == .select)
    }

    @Test func 멀리_떨어진_두_번째_클릭은_선택을_반환한다() {
        var tracker = TaskRowTapTracker()

        #expect(tracker.registerTap(at: CGPoint(x: 40, y: 20), timestamp: 10.0, doubleClickInterval: 0.5) == .select)
        #expect(tracker.registerTap(at: CGPoint(x: 120, y: 20), timestamp: 10.2, doubleClickInterval: 0.5) == .select)
    }

    @Test func 초기화_후의_빠른_클릭은_선택을_반환한다() {
        var tracker = TaskRowTapTracker()

        #expect(tracker.registerTap(at: CGPoint(x: 40, y: 20), timestamp: 10.0, doubleClickInterval: 0.5) == .select)
        tracker.reset()
        #expect(tracker.registerTap(at: CGPoint(x: 40, y: 20), timestamp: 10.1, doubleClickInterval: 0.5) == .select)
    }
}
