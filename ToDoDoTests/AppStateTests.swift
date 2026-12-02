import Testing
import Foundation
import SwiftData
@testable import ToDoDo

@MainActor
struct AppStateTests {
    private func makeState() -> AppState {
        let state = AppState(today: day(2026, 12, 2))
        state.calendar = testCalendar
        return state
    }

    @Test func 같은_날에는_today가_바뀌지_않는다() {
        let state = makeState()
        let before = state.today
        state.refreshToday(now: day(2026, 12, 2, hour: 18))
        #expect(state.today == before)
    }

    @Test func 날이_바뀌면_today가_갱신된다() {
        let state = makeState()
        let next = testCalendar.date(from: DateComponents(year: 2026, month: 12, day: 3, hour: 0, minute: 1))!
        state.refreshToday(now: next)
        #expect(testCalendar.isDate(state.today, inSameDayAs: day(2026, 12, 3)))
    }

    @Test func 오늘에서_만든_할일은_When이_오늘() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let state = AppState(today: day(2026, 12, 2, hour: 9))  // 자정이 아닌 시각
        state.calendar = testCalendar
        state.sidebar = .smart(.today)
        let item = state.makeNewItem(in: context, groups: [], tags: [])
        let when = try #require(item.whenDate)
        #expect(when == testCalendar.startOfDay(for: state.today))  // 시각 없이 날짜만
        #expect(testCalendar.isDate(when, inSameDayAs: state.today))
        #expect(state.selectedItemID == item.persistentModelID)
        #expect(state.rules.isInToday(item))
    }

    @Test func 그룹에서_만든_할일은_그_그룹에_속한다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let other = TodoGroup()
        let group = TodoGroup()
        context.insert(other)
        context.insert(group)
        let state = makeState()
        state.sidebar = .group(group.persistentModelID)
        let item = state.makeNewItem(in: context, groups: [other, group], tags: [])
        #expect(item.group?.persistentModelID == group.persistentModelID)
        #expect(item.whenDate == nil)
        #expect(state.selectedItemID == item.persistentModelID)
    }

    @Test func 고정됨에서_만든_할일은_고정된다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let state = makeState()
        state.sidebar = .smart(.pinned)
        let item = state.makeNewItem(in: context, groups: [], tags: [])
        #expect(item.isPinned)
        #expect(item.whenDate == nil)
    }

    @Test func 태그에서_만든_할일은_그_태그를_가진다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let tag = TodoTag()
        context.insert(tag)
        let state = makeState()
        state.sidebar = .tag(tag.persistentModelID)
        let item = state.makeNewItem(in: context, groups: [], tags: [tag])
        #expect(item.sortedTags.map(\.persistentModelID) == [tag.persistentModelID])
    }

    @Test func 다가오는_일에서_만든_할일은_When이_내일() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let state = makeState()
        state.sidebar = .smart(.upcoming)
        let item = state.makeNewItem(in: container.mainContext, groups: [], tags: [])
        #expect(state.rules.isUpcoming(item))
    }

    @Test func Logbook에서_만들면_오늘로_바뀐다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let state = AppState(today: day(2026, 12, 2, hour: 9))  // 자정이 아닌 시각
        state.calendar = testCalendar
        state.sidebar = .smart(.logbook)
        let item = state.makeNewItem(in: container.mainContext, groups: [], tags: [])
        #expect(item.whenDate == testCalendar.startOfDay(for: state.today))
        #expect(state.sidebar == .smart(.today))
        #expect(state.rules.isInToday(item))
    }

    @Test func 사라진_그룹_선택은_오늘로_돌아간다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let group = TodoGroup()
        context.insert(group)
        let state = makeState()
        state.sidebar = .group(group.persistentModelID)
        state.validateSidebar(groups: [group], tags: [])
        #expect(state.sidebar == .group(group.persistentModelID))
        state.validateSidebar(groups: [], tags: [])
        #expect(state.sidebar == .smart(.today))
    }

    @Test func 사라진_태그_선택은_오늘로_돌아간다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let tag = TodoTag()
        context.insert(tag)
        let state = makeState()
        state.sidebar = .tag(tag.persistentModelID)
        state.validateSidebar(groups: [], tags: [])
        #expect(state.sidebar == .smart(.today))
        state.sidebar = .unclassified
        state.validateSidebar(groups: [], tags: [])
        #expect(state.sidebar == .unclassified)
    }

    @Test func 선택_중인_그룹을_지우면_오늘로_돌아간다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let group = GroupEditing.makeGroup(existing: [], in: context)
        let item = TodoItem()
        context.insert(item)
        item.group = group
        try context.save()
        let state = makeState()
        state.sidebar = .group(group.persistentModelID)
        state.deleteGroup(group, in: context)
        #expect(state.sidebar == .smart(.today))
        #expect(item.group == nil)
    }

    @Test func 미분류에서_만든_할일은_기본값이_없다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let state = makeState()
        for selection in [SidebarSelection.unclassified] {
            state.sidebar = selection
            let item = state.makeNewItem(in: context, groups: [], tags: [])
            #expect(item.whenDate == nil)
            #expect(item.group == nil)
            #expect(!item.isPinned)
            #expect((item.tags ?? []).isEmpty)
        }
    }

    @Test func 저장한_뒤에도_선택_ID가_새_할일과_같다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let state = makeState()
        let item = state.makeNewItem(in: context, groups: [], tags: [])
        try context.save()
        #expect(state.selectedItemID == item.persistentModelID)
    }
}
