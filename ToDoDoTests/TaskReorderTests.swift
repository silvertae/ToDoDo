import Foundation
import SwiftData
import Testing
@testable import ToDoDo

@MainActor
struct TaskReorderTests {
    @Test func 첫_행과_마지막_행_사이에서_이동하고_순서를_저장한다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let items = try makeItems(in: context)
        #expect(TaskReorder.move(items[0].persistentModelID, relativeTo: items[2].persistentModelID,
                                 placement: .after, in: .unclassified, context: context))
        #expect(TodoSort.inGroup(items).map(\.title) == ["B", "C", "A"])
        #expect(TaskReorder.move(items[0].persistentModelID, relativeTo: items[1].persistentModelID,
                                 placement: .before, in: .unclassified, context: context))
        #expect(TodoSort.inGroup(items).map(\.title) == ["A", "B", "C"])
    }

    @Test func 사용자_그룹에서만_수동_순서를_표시한다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let items = try makeItems(in: context)
        let group = TodoGroup()
        context.insert(group)
        items[0].group = group
        items[1].group = group
        try context.save()

        #expect(TaskReorder.move(items[1].persistentModelID, relativeTo: items[0].persistentModelID,
                                 placement: .before, in: .group(group.persistentModelID), context: context))
        let rules = ListRules(today: .now, calendar: .current)
        #expect(rules.items(in: group, from: items).map(\.title) == ["B", "A"])
        #expect(rules.items(in: nil, from: items).map(\.title) == ["C"])
        #expect(items[2].manualOrder == nil)
    }

    @Test func 무효한_드롭은_순서를_저장하지_않는다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let items = try makeItems(in: context)
        let a = items[0].persistentModelID
        let b = items[1].persistentModelID
        var saves = 0
        let commit: Persistence.Commit = { _ in saves += 1 }
        #expect(!TaskReorder.move(a, relativeTo: a, placement: .after, in: .unclassified, context: context, commit: commit))
        #expect(!TaskReorder.move(a, relativeTo: b, placement: .before, in: .unclassified, context: context, commit: commit))
        items[1].isPinned = true
        #expect(!TaskReorder.move(a, relativeTo: b, placement: .after, in: .unclassified, context: context, commit: commit))
        items[1].isPinned = false
        items[1].deletedAt = .now
        #expect(!TaskReorder.move(a, relativeTo: b, placement: .after, in: .unclassified, context: context, commit: commit))
        items[1].deletedAt = nil
        let group = TodoGroup()
        context.insert(group)
        items[1].group = group
        #expect(!TaskReorder.move(a, relativeTo: b, placement: .after, in: .unclassified, context: context, commit: commit))
        #expect(saves == 0)
        #expect(items.allSatisfy { $0.manualOrder == nil })
    }

    @Test func 저장_실패는_이전_순서값을_복구한다() throws {
        enum SaveError: Error { case failed }
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let items = try makeItems(in: context)
        items[0].manualOrder = 4
        items[0].notes = "다른 편집"
        #expect(!TaskReorder.move(items[0].persistentModelID, relativeTo: items[2].persistentModelID,
                                  placement: .after, in: .unclassified, context: context,
                                  commit: { _ in throw SaveError.failed }))
        #expect(items.map(\.manualOrder) == [4, nil, nil])
        #expect(items[0].notes == "다른 편집")
    }

    @Test func 완료와_휴지통에서_돌아오면_이전_위치로_복원된다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let items = try makeItems(in: context, titles: ["A", "B", "C", "D"])
        items[1].completedAt = .now
        items[2].deletedAt = .now
        #expect(TaskReorder.move(items[3].persistentModelID, relativeTo: items[0].persistentModelID,
                                 placement: .before, in: .unclassified, context: context))
        items[1].completedAt = nil
        items[2].deletedAt = nil
        let added = TodoItem()
        added.title = "E"
        added.deadline = .distantPast
        #expect(TodoSort.inGroup(items + [added]).map(\.title) == ["D", "B", "C", "A", "E"])
        #expect(TodoSort.sorted(items + [added]).first === added)
    }

    @Test func 그룹과_고정_구간을_바꾸면_기존_순서값을_지운다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let item = try #require(makeItems(in: context).first)
        let group = TodoGroup()
        context.insert(group)
        item.manualOrder = 3
        ItemActions.togglePin(item)
        #expect(item.manualOrder == nil)
        item.manualOrder = 2
        #expect(ItemActions.moveToGroup(item, to: group))
        #expect(item.manualOrder == nil)
        item.manualOrder = 1
        try context.save()
        GroupEditing.delete(group, in: context)
        try context.save()
        #expect(item.group == nil)
        #expect(item.manualOrder == nil)
    }

    @Test func 오늘과_다가오는_일은_각_목록과_날짜_구역의_순서를_저장한다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let items = try makeItems(in: context, titles: ["A", "B", "C", "D", "E"])
        let today = Calendar.current.startOfDay(for: .now)
        let rules = ListRules(today: today, calendar: .current)
        let tomorrow = try #require(rules.calendar.date(byAdding: .day, value: 1, to: today))
        let later = try #require(rules.calendar.date(byAdding: .day, value: 2, to: today))
        for item in items.prefix(2) { item.whenDate = today }
        for item in items[2...3] { item.whenDate = tomorrow }
        items[4].whenDate = later

        #expect(TaskReorder.move(items[1].persistentModelID, relativeTo: items[0].persistentModelID,
                                 placement: .before, in: .smart(.today), rules: rules, context: context))
        #expect(TaskReorder.move(items[3].persistentModelID, relativeTo: items[2].persistentModelID,
                                 placement: .before, in: .smart(.upcoming), rules: rules, context: context))
        #expect(!TaskReorder.move(items[3].persistentModelID, relativeTo: items[4].persistentModelID,
                                  placement: .after, in: .smart(.upcoming), rules: rules, context: context))
        #expect(rules.items(for: .today, from: items).map(\.title) == ["B", "A"])
        #expect(rules.items(for: .upcoming, from: items).map(\.title) == ["D", "C", "E"])
        #expect(rules.items(in: nil, from: items).map(\.title) == ["A", "B", "C", "D", "E"])
    }

    @Test func 다가오는_날의_예정과_마감은_해당_날짜의_순서만_바꾼다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let items = try makeItems(in: context)
        let today = day(2026, 12, 2, hour: 0)
        let future = day(2026, 12, 5, hour: 0)
        let later = day(2026, 12, 8, hour: 0)
        let rules = ListRules(today: today, calendar: testCalendar)
        let a = items[0]
        let b = items[1]
        let c = items[2]
        a.whenDate = today
        a.deadline = day(2026, 12, 5, hour: 19)
        b.whenDate = future
        b.deadline = later
        c.whenDate = later
        let todayOrder = TaskListOrder.today(pinned: false)
        let laterOrder = TaskListOrder.upcoming(later, pinned: false)
        try todayOrder.setRank(8, on: a)
        try laterOrder.setRank(9, on: b)
        try context.save()

        #expect(TaskReorder.move(b.persistentModelID, relativeTo: a.persistentModelID, placement: .before,
                                 in: .smart(.upcoming), upcomingDay: day(2026, 12, 5, hour: 12),
                                 rules: rules, context: context))
        #expect(!TaskReorder.move(b.persistentModelID, relativeTo: c.persistentModelID, placement: .after,
                                  in: .smart(.upcoming), upcomingDay: future, rules: rules, context: context))

        let futureOrder = TaskListOrder.upcoming(future, pinned: false)
        #expect(futureOrder.rank(b) == 0)
        #expect(futureOrder.rank(a) == 1)
        #expect(futureOrder.rank(c) == nil)
        #expect(todayOrder.rank(a) == 8)
        #expect(laterOrder.rank(b) == 9)
    }

    @Test func 고정됨과_태그는_다른_목록의_수동_순서에_영향을_주지_않는다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let items = try makeItems(in: context)
        let tag = TodoTag()
        context.insert(tag)
        for item in items {
            item.isPinned = true
            item.tags = [tag]
        }
        try context.save()
        let rules = ListRules(today: .now, calendar: .current)
        #expect(TaskReorder.move(items[2].persistentModelID, relativeTo: items[0].persistentModelID,
                                 placement: .before, in: .smart(.pinned), rules: rules, context: context))
        #expect(TaskReorder.move(items[0].persistentModelID, relativeTo: items[2].persistentModelID,
                                 placement: .after, in: .tag(tag.persistentModelID), rules: rules, context: context))
        #expect(rules.items(for: .pinned, from: items).map(\.title) == ["C", "A", "B"])
        #expect(rules.items(tagged: tag, from: items).map(\.title) == ["B", "C", "A"])
    }

    private func makeItems(in context: ModelContext, titles: [String] = ["A", "B", "C"]) throws -> [TodoItem] {
        let items = titles.enumerated().map { index, title in
            let item = TodoItem()
            item.title = title
            item.createdAt = Date(timeIntervalSince1970: Double(index))
            context.insert(item)
            return item
        }
        try context.save()
        return items
    }
}
