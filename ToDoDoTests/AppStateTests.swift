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

    @Test func 새_할일을_만들면_제목_편집_요청이_그_할일을_가리킨다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let state = makeState()
        #expect(state.titleEditRequestID == nil)
        _ = state.makeNewItem(in: container.mainContext, groups: [], tags: [])
        #expect(state.titleEditRequestID == state.selectedItemID)
        #expect(state.titleEditRequestID != nil)
    }

    // MARK: - 완료·삭제 되돌리기

    /// a, b, c 세 할 일을 만들어 저장하고 돌려준다.
    private func makeThree(in context: ModelContext) throws -> [TodoItem] {
        let items = ["a", "b", "c"].map { title -> TodoItem in
            let item = TodoItem()
            item.title = title
            context.insert(item)
            return item
        }
        try context.save()
        return items
    }

    @Test func 완료하면_되돌리기_알림과_다음_선택() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let items = try makeThree(in: context)
        let order = items.map(\.persistentModelID)
        let state = makeState()
        state.selectedItemID = items[1].persistentModelID
        state.toggleComplete(items[1], order: order, in: context)
        let stamp = try #require(items[1].completedAt)
        #expect(state.selectedItemID == items[2].persistentModelID)
        #expect(state.undoToast == .completed(itemID: items[1].persistentModelID, stamp: stamp))
    }

    @Test func 마지막_줄을_완료하면_이전_줄이_선택된다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let items = try makeThree(in: context)
        let state = makeState()
        state.selectedItemID = items[2].persistentModelID
        state.toggleComplete(items[2], order: items.map(\.persistentModelID), in: context)
        #expect(state.selectedItemID == items[1].persistentModelID)
    }

    @Test func 선택되지_않은_줄을_완료하면_선택은_그대로() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let items = try makeThree(in: context)
        let state = makeState()
        state.selectedItemID = items[0].persistentModelID
        state.toggleComplete(items[1], order: items.map(\.persistentModelID), in: context)
        #expect(state.selectedItemID == items[0].persistentModelID)
    }

    @Test func 되돌리기는_완료를_취소한다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let items = try makeThree(in: context)
        let state = makeState()
        state.toggleComplete(items[1], order: items.map(\.persistentModelID), in: context)
        #expect(items[1].completedAt != nil)
        state.undo(in: context)
        #expect(items[1].completedAt == nil)
        #expect(state.undoToast == nil)
        #expect(!context.hasChanges)
    }

    @Test func 완료를_되돌리면_그_할_일이_다시_선택된다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let items = try makeThree(in: context)
        let order = items.map(\.persistentModelID)
        let state = makeState()
        state.selectedItemID = items[1].persistentModelID
        state.toggleComplete(items[1], order: order, in: context)
        #expect(state.selectedItemID == items[2].persistentModelID)
        state.undo(in: context)
        #expect(state.selectedItemID == items[1].persistentModelID)
    }

    @Test func 완료를_취소하면_이전_되돌리기_알림이_사라진다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let items = try makeThree(in: context)
        let order = items.map(\.persistentModelID)
        let state = makeState()
        state.toggleComplete(items[0], order: order, in: context)
        #expect(state.undoToast != nil)
        // 완료된 다른 줄을 다시 눌러 완료 취소 (Logbook 상황)
        state.toggleComplete(items[0], order: order, in: context)
        #expect(items[0].completedAt == nil)
        #expect(state.undoToast == nil)
    }

    @Test func 삭제를_되돌리면_같은_할_일이_선택된다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let items = try makeThree(in: context)
        let state = makeState()
        state.selectedItemID = items[1].persistentModelID
        state.delete(items[1], order: items.map(\.persistentModelID), in: context)
        #expect(state.selectedItemID == items[2].persistentModelID)
        guard case .deleted = state.undoToast else {
            Issue.record("삭제 알림이 없다")
            return
        }
        state.undo(in: context)
        let id = try #require(state.selectedItemID)
        let all = try context.fetch(FetchDescriptor<TodoItem>())
        let restored = try #require(all.first { $0.persistentModelID == id })
        #expect(restored === items[1])
        #expect(restored.deletedAt == nil)
        #expect(restored.title == "b")
        #expect(all.count == 3)
        #expect(state.undoToast == nil)
    }

    @Test func 오늘로_보내기와_고정은_저장된다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let items = try makeThree(in: context)
        let state = makeState()
        state.sendToToday(items[0], in: context)
        #expect(!context.hasChanges)
        state.togglePin(items[0], in: context)
        #expect(!context.hasChanges)
        #expect(items[0].whenDate == testCalendar.startOfDay(for: state.today))
        #expect(items[0].isPinned)
    }

    @Test func 목록_포커스_요청은_값을_바꾼다() {
        let state = makeState()
        let before = state.listFocusRequest
        state.requestListFocus()
        #expect(state.listFocusRequest != before)
    }

    @Test func 같은_내용의_알림이_다시_떠도_번호는_늘어난다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let items = try makeThree(in: context)
        let order = items.map(\.persistentModelID)
        let state = makeState()
        let start = state.undoToastSerial
        state.toggleComplete(items[0], order: order, in: context)
        #expect(state.undoToastSerial == start + 1)
        // 완료 취소는 알림을 띄우지 않으므로 번호도 그대로
        state.toggleComplete(items[0], order: order, in: context)
        #expect(state.undoToastSerial == start + 1)
        state.delete(items[1], order: order, in: context)
        #expect(state.undoToastSerial == start + 2)
    }

    @Test func 완료_저장이_실패하면_완료_알림을_띄우지_않는다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let items = try makeThree(in: context)
        let order = items.map(\.persistentModelID)
        let state = makeState()
        state.commit = failingCommit
        state.selectedItemID = items[1].persistentModelID
        state.toggleComplete(items[1], order: order, in: context)
        if case .completed = state.undoToast { Issue.record("저장 실패인데 완료 알림이 떴다") }
        #expect(state.selectedItemID == items[1].persistentModelID)
        #expect(items[1].completedAt == nil)
    }

    @Test func 삭제_저장이_실패하면_삭제_알림을_띄우지_않는다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let items = try makeThree(in: context)
        let state = makeState()
        state.commit = failingCommit
        state.delete(items[1], order: items.map(\.persistentModelID), in: context)
        if case .deleted = state.undoToast { Issue.record("저장 실패인데 삭제 알림이 떴다") }
    }

    @Test func 저장_실패_알림은_번호를_늘린다() {
        let state = makeState()
        let start = state.undoToastSerial
        state.showSaveFailure()
        state.showSaveFailure()
        #expect(state.undoToast == .saveFailed)
        #expect(state.undoToastSerial == start + 2)
    }

    @Test func 저장_실패_알림은_되돌리기로_아무것도_안한다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let items = try makeThree(in: context)
        let state = makeState()
        state.selectedItemID = items[0].persistentModelID
        state.showSaveFailure()
        state.undo(in: context)
        #expect(state.undoToast == nil)
        #expect(state.selectedItemID == items[0].persistentModelID)
        #expect(try context.fetch(FetchDescriptor<TodoItem>()).count == 3)
    }

    @Test func 검색_결과를_열면_목록을_옮기고_선택하고_닫는다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let items = try makeThree(in: context)
        let id = items[0].persistentModelID
        let state = makeState()
        state.isSearchPresented = true
        let before = state.listFocusRequest
        state.openSearchResult(.smart(.logbook), itemID: id)
        #expect(state.sidebar == .smart(.logbook))
        #expect(state.selectedItemID == id)
        #expect(state.isSearchPresented == false)
        #expect(state.listFocusRequest != before)
    }

    @Test func 목적지만_열면_선택을_비운다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let items = try makeThree(in: context)
        let group = TodoGroup()
        context.insert(group)
        try context.save()
        let state = makeState()
        state.selectedItemID = items[0].persistentModelID
        state.openSearchResult(.group(group.persistentModelID), itemID: nil)
        #expect(state.selectedItemID == nil)
        #expect(state.sidebar == .group(group.persistentModelID))
    }

    // MARK: - 목록을 바꾼 직후에도 선택이 남아야 하는 경우 (목록이 보이지 않는 선택을 풀 때 함께 풀리면 안 됨)

    /// 지금 사이드바 목록에 화면상 보이는 줄 ID들 (TaskListView와 같은 계산)
    private func visibleOrder(_ state: AppState, in context: ModelContext) throws -> [PersistentIdentifier] {
        let sections = TaskListSections.make(
            selection: state.sidebar,
            items: try context.fetch(FetchDescriptor<TodoItem>()),
            groups: try context.fetch(FetchDescriptor<TodoGroup>()),
            tags: try context.fetch(FetchDescriptor<TodoTag>()),
            rules: state.rules, dueText: state.dueText)
        return TaskListSections.visibleOrder(sections)
    }

    @Test func Logbook에서_새로_만들면_오늘_목록에_보인다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let state = makeState()
        state.sidebar = .smart(.logbook)
        state.makeNewItem(in: context, groups: [], tags: [])
        let order = try visibleOrder(state, in: context)
        let selected = try #require(state.selectedItemID)
        #expect(order.contains(selected))
        #expect(KeyboardNavigation.selectionAfterListChange(selected, in: order) == selected)
    }

    @Test func 검색_결과의_할_일은_목적지_목록에_보인다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let items = try makeThree(in: context)  // a: 그룹, b: 완료, c: 미분류
        let group = TodoGroup()
        context.insert(group)
        items[0].group = group
        items[1].completedAt = day(2026, 12, 1, hour: 10)
        try context.save()
        let state = makeState()
        for item in items {
            state.openSearchResult(SearchMatcher.destination(for: item), itemID: item.persistentModelID)
            let order = try visibleOrder(state, in: context)
            #expect(order.contains(item.persistentModelID), "\(item.title)")
        }
    }

    // MARK: - 할 일 메뉴 단축키(⌘T·⌘D·⌘P·⌘⇧M)는 지금 목록에 보이는 선택에만
    // TaskListView가 그리는 순서를 visibleOrder에 넣는 것을 refreshVisible로 흉내 낸다.

    private func refreshVisible(_ state: AppState, in context: ModelContext) throws {
        state.visibleOrder = try visibleOrder(state, in: context)
    }

    @Test func 선택이_목록에_보일_때만_isSelectionVisible() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let items = try makeThree(in: context)  // 날짜 없음 → 미분류
        let state = makeState()
        state.sidebar = .unclassified
        try refreshVisible(state, in: context)
        #expect(!state.isSelectionVisible)  // 선택 없음
        state.selectedItemID = items[0].persistentModelID
        #expect(state.isSelectionVisible)
        state.sidebar = .smart(.today)
        try refreshVisible(state, in: context)
        #expect(!state.isSelectionVisible)  // 오늘 목록에는 없음 (선택은 남아 있음)
        #expect(state.selectedItemID == items[0].persistentModelID)
    }

    @Test func 고정됨에서_고정_해제하면_보이지_않는다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let item = try makeThree(in: context)[0]
        item.isPinned = true
        let state = makeState()
        state.sidebar = .smart(.pinned)
        state.selectedItemID = item.persistentModelID
        try refreshVisible(state, in: context)
        #expect(state.isSelectionVisible)
        state.togglePin(item, in: context)
        try refreshVisible(state, in: context)
        #expect(!state.isSelectionVisible)
        #expect(state.selectedItemID == item.persistentModelID)  // 상세 패널은 그대로
    }

    @Test func 그룹에서_다른_그룹으로_옮기면_보이지_않는다() throws {
        // ⌘⇧M·상세의 그룹 바꾸기·사이드바로 끌어 옮기기 모두 ItemActions.moveToGroup을 쓴다.
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let item = try makeThree(in: context)[0]
        let a = TodoGroup(), b = TodoGroup()
        context.insert(a); context.insert(b)
        item.group = a
        try context.save()
        let state = makeState()
        state.sidebar = .group(a.persistentModelID)
        state.selectedItemID = item.persistentModelID
        try refreshVisible(state, in: context)
        #expect(state.isSelectionVisible)
        _ = ItemActions.moveToGroup(item, to: b)
        try refreshVisible(state, in: context)
        #expect(!state.isSelectionVisible)
    }

    @Test func 다가오는_일에서_오늘로_보내면_보이지_않는다() throws {
        // 상세에서 날짜를 바꿔 목록에서 빠지는 경우도 같다 (whenDate가 바뀜).
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let item = try makeThree(in: context)[0]
        item.whenDate = day(2026, 12, 3)
        let state = makeState()  // 오늘 12/2
        state.sidebar = .smart(.upcoming)
        state.selectedItemID = item.persistentModelID
        try refreshVisible(state, in: context)
        #expect(state.isSelectionVisible)
        state.sendToToday(item, in: context)
        try refreshVisible(state, in: context)
        #expect(!state.isSelectionVisible)
    }

    @Test func 자정이_지나_목록에서_빠지면_보이지_않는다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let item = try makeThree(in: context)[0]
        item.whenDate = day(2026, 12, 3)
        let state = makeState()
        state.sidebar = .smart(.upcoming)
        state.selectedItemID = item.persistentModelID
        try refreshVisible(state, in: context)
        #expect(state.isSelectionVisible)
        state.refreshToday(now: day(2026, 12, 3, hour: 0))
        try refreshVisible(state, in: context)
        #expect(!state.isSelectionVisible)
    }

    @Test func 목록을_바꾼_뒤_되돌리기로_선택된_할_일은_보이지_않는다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let items = try makeThree(in: context)
        items.forEach { $0.whenDate = day(2026, 12, 2) }  // 셋 다 오늘
        let state = makeState()
        try refreshVisible(state, in: context)
        state.selectedItemID = items[0].persistentModelID
        state.toggleComplete(items[0], order: state.visibleOrder, in: context)
        state.sidebar = .smart(.pinned)
        try refreshVisible(state, in: context)
        state.undo(in: context)
        try refreshVisible(state, in: context)
        #expect(state.selectedItemID == items[0].persistentModelID)
        #expect(!state.isSelectionVisible)
    }
}
