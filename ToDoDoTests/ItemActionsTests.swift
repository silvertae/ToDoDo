import Testing
import Foundation
import SwiftData
@testable import ToDoDo

@MainActor
struct ItemActionsTests {
    @Test func 완료_토글은_시각을_돌려준다() {
        let item = TodoItem()
        let now = day(2026, 12, 2, hour: 10)
        let stamp = ItemActions.toggleComplete(item, now: now)
        #expect(stamp == now)
        #expect(item.completedAt == now)
        let again = ItemActions.toggleComplete(item, now: day(2026, 12, 2, hour: 11))
        #expect(again == nil)
        #expect(item.completedAt == nil)
    }

    @Test func 완료_되돌리기는_시각이_같을_때만() throws {
        let item = TodoItem()
        let stamp = try #require(ItemActions.toggleComplete(item, now: day(2026, 12, 2, hour: 10)))
        let later = day(2026, 12, 2, hour: 12)
        item.completedAt = later
        ItemActions.undoComplete(item, stamp: stamp)
        #expect(item.completedAt == later)
        item.completedAt = stamp
        ItemActions.undoComplete(item, stamp: stamp)
        #expect(item.completedAt == nil)
    }

    @Test func 오늘로는_그날_0시() {
        let item = TodoItem()
        let today = day(2026, 12, 2, hour: 23)
        ItemActions.sendToToday(item, today: today, calendar: testCalendar)
        #expect(item.whenDate == testCalendar.startOfDay(for: today))
    }

    @Test func 고정_토글() {
        let item = TodoItem()
        ItemActions.togglePin(item)
        #expect(item.isPinned)
        ItemActions.togglePin(item)
        #expect(!item.isPinned)
    }
}
