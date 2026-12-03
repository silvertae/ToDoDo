import Testing
import Foundation
import SwiftData
@testable import ToDoDo

@MainActor
struct TaskListSectionsTests {
    private let today = day(2026, 12, 2)
    private var rules: ListRules { ListRules(today: today, calendar: testCalendar) }
    private var dueText: DueText { DueText(today: today, calendar: testCalendar) }

    private func make(_ title: String, when: Date? = nil, pinned: Bool = false,
                      in context: ModelContext) -> TodoItem {
        let item = TodoItem()
        item.title = title
        item.whenDate = when
        item.isPinned = pinned
        context.insert(item)
        return item
    }

    private func sections(_ selection: SidebarSelection, _ items: [TodoItem]) -> [TaskListSection] {
        TaskListSections.make(selection: selection, items: items, groups: [], tags: [],
                              rules: rules, dueText: dueText)
    }

    @Test func 오늘은_고정됨_구역이_먼저() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let a = make("일반1", when: day(2026, 12, 2), in: context)
        let p = make("고정", when: day(2026, 12, 2), pinned: true, in: context)
        let b = make("일반2", when: day(2026, 12, 2), in: context)
        try context.save()

        let result = sections(.smart(.today), [a, p, b])
        #expect(result.compactMap(\.title) == ["고정됨", "오늘 할 일"])
        #expect(TaskListSections.visibleOrder(result).first == p.persistentModelID)
    }

    @Test func 다가오는_일은_날짜_묶음_순서() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let late = make("늦음", when: day(2026, 12, 5), in: context)
        let early = make("빠름", when: day(2026, 12, 3), in: context)
        try context.save()

        let result = sections(.smart(.upcoming), [late, early])
        #expect(TaskListSections.visibleOrder(result) == [early.persistentModelID, late.persistentModelID])
        #expect(result.count == 2)
    }

    @Test func 지워진_그룹_선택은_빈_목록() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let group = TodoGroup()
        context.insert(group)
        let item = make("a", when: day(2026, 12, 2), in: context)
        try context.save()
        let gone = group.persistentModelID
        context.delete(group)
        try context.save()

        let result = sections(.group(gone), [item])
        #expect(result.allSatisfy { $0.items.isEmpty })
    }
}
