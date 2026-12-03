import Testing
import Foundation
import SwiftData
@testable import ToDoDo

@MainActor
struct SampleDataTests {
    @Test func 천개_생성() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let seeded = try SampleData.seedIfEmpty(count: 1000, in: context, now: day(2026, 12, 3), calendar: testCalendar)
        #expect(seeded)
        #expect(try context.fetchCount(FetchDescriptor<TodoItem>()) == 1000)
        #expect(try context.fetchCount(FetchDescriptor<TodoGroup>()) == 5)
        #expect(try context.fetchCount(FetchDescriptor<TodoTag>()) == 10)

        let items = try context.fetch(FetchDescriptor<TodoItem>())
        #expect(items.contains { $0.isCompleted })
        #expect(items.contains { $0.isPinned })
        #expect(items.contains { $0.deadline != nil })
        #expect(items.contains { $0.group == nil })
        #expect(items.contains { !($0.subtasks ?? []).isEmpty })
    }

    @Test func 두번째는_건너뜀() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        _ = try SampleData.seedIfEmpty(count: 1000, in: context, now: day(2026, 12, 3), calendar: testCalendar)
        let again = try SampleData.seedIfEmpty(count: 1000, in: context, now: day(2026, 12, 3), calendar: testCalendar)
        #expect(!again)
        #expect(try context.fetchCount(FetchDescriptor<TodoItem>()) == 1000)
    }
}
