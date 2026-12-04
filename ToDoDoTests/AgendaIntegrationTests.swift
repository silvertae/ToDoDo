import Foundation
import SwiftData
import Testing
@testable import ToDoDo

@MainActor
struct AgendaIntegrationTests {
    @Test func 예정과_마감에_중복_표시된_할_일은_키보드로_한_번만_선택한다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let first = TodoItem()
        let second = TodoItem()
        context.insert(first)
        context.insert(second)
        try context.save()

        let sections = [
            TaskListSection(id: "first", title: nil, items: [first]),
            TaskListSection(id: "second", title: nil, items: [second, first]),
        ]
        #expect(TaskListSections.visibleOrder(sections) == [first.persistentModelID, second.persistentModelID])
    }

    @Test func 날짜와_태그를_고른_캘린더에서_추가한_할_일은_해당_필터에_남는다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let tag = TodoTag()
        tag.name = "회의"
        context.insert(tag)
        try context.save()

        let now = day(2026, 12, 4)
        let date = day(2027, 1, 9)
        let state = AppState(today: now)
        state.calendar = testCalendar
        state.sidebar = .smart(.upcoming)
        state.upcomingDay = date
        state.selectedTagFilter = .init(tag)
        let item = state.makeNewItem(in: context, groups: [], tags: [tag])

        #expect(item.whenDate == date)
        #expect(item.tags?.map(\.persistentModelID) == [tag.persistentModelID])
        #expect(state.selectedItemID == item.persistentModelID)
        state.openSearchResult(.smart(.upcoming), itemID: nil)
        #expect(state.upcomingDay == nil)
        #expect(state.selectedTagFilter == nil)
    }
}
