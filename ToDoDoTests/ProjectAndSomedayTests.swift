import Foundation
import SwiftData
import Testing
@testable import ToDoDo

@MainActor
struct ProjectAndSomedayTests {
    private let today = day(2026, 12, 2)
    private var rules: ListRules { ListRules(today: today, calendar: testCalendar) }

    @Test func 언젠가는_실행일을_지우고_마감일은_예정에_남긴다() {
        let item = TodoItem()
        item.whenDate = today
        item.deadline = day(2026, 12, 4)
        let unscheduled = TodoItem()

        ItemActions.setWhen(item, date: nil, isSomeday: true)
        #expect(item.whenDate == nil)
        #expect(item.deadline == day(2026, 12, 4))
        #expect(rules.items(for: .someday, from: [unscheduled, item]) == [item])
        #expect(!rules.isInToday(item))
        #expect(rules.isUpcoming(item))

        ItemActions.sendToToday(item, today: today, calendar: testCalendar)
        #expect(!item.isSomeday)
        #expect(rules.items(for: .someday, from: [unscheduled, item]).isEmpty)
        #expect(rules.isInToday(item))
        #expect(item.deadline == day(2026, 12, 4))
    }

    @Test func 프로젝트_이동과_삭제_후에도_할_일이_그룹에_남는다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let project = TodoProject()
        let group = TodoGroup()
        let item = TodoItem()
        context.insert(project)
        context.insert(group)
        context.insert(item)
        #expect(ItemActions.moveToProject(item, to: project))
        #expect(rules.items(in: nil, from: [item]).isEmpty)
        #expect(rules.items(inProject: project.persistentModelID, from: [item]) == [item])
        #expect(SearchMatcher.destination(for: item) == .project(project.persistentModelID))
        ProjectEditing.update(project, name: "옮긴 프로젝트", group: group)
        #expect(rules.items(in: group, from: [item]) == [item])
        #expect(item.group === group)
        try context.save()

        context.delete(project)
        try context.save()
        let retained = try #require(context.fetch(FetchDescriptor<TodoItem>()).first)
        #expect(retained.project == nil)
        #expect(retained.effectiveGroup === group)
    }

    @Test func 프로젝트_할_일을_같은_그룹으로_직접_옮길_수_있다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let project = TodoProject()
        let group = TodoGroup()
        let item = TodoItem()
        context.insert(project)
        context.insert(group)
        context.insert(item)
        ProjectEditing.update(project, name: "프로젝트", group: group)
        #expect(ItemActions.moveToProject(item, to: project))
        ItemActions.setWhen(item, date: today, isSomeday: false)
        #expect(rules.isInToday(item))
        ItemActions.setWhen(item, date: day(2026, 12, 3), isSomeday: false)
        #expect(rules.isUpcoming(item))

        #expect(ItemActions.moveToGroup(item, to: group))
        #expect(item.project == nil)
        #expect(item.effectiveGroup === group)
    }

    @Test func 빠른_입력에서_언젠가와_마감일을_함께_저장한다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        var draft = QuickEntryDraft()
        draft.title = "저장할 일"
        draft.isSomeday = true
        draft.deadline = day(2026, 12, 9, hour: 12)

        let saved = try draft.save(groups: [], calendar: testCalendar, in: container.mainContext)
        let item = try #require(saved)
        #expect(item.isSomeday)
        #expect(item.whenDate == nil)
        #expect(item.deadline == day(2026, 12, 9, hour: 0))
    }
}
