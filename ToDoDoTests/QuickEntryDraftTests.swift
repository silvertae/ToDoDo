import Testing
import SwiftData
@testable import ToDoDo

@MainActor
struct QuickEntryDraftTests {
    @Test func 제목이_비면_저장하지_않는다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        var draft = QuickEntryDraft()
        draft.title = "  "
        #expect(draft.canSave == false)
        #expect(try draft.save(groups: [], calendar: testCalendar, in: context) == nil)
        #expect(try context.fetch(FetchDescriptor<TodoItem>()).isEmpty)
    }

    @Test func 모든_값을_옮겨_저장한다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let g = TodoGroup()
        g.name = "업무"
        context.insert(g)
        try context.save()
        var draft = QuickEntryDraft()
        draft.title = " 패치 배포 "
        draft.notes = "서버 A"
        draft.whenDate = day(2026, 12, 3, hour: 15)
        draft.deadline = day(2026, 12, 5, hour: 9)
        draft.priority = .high
        draft.groupID = g.persistentModelID
        draft.tagText = "배포"
        let item = try #require(try draft.save(groups: [g], calendar: testCalendar, in: context))
        #expect(item.title == "패치 배포")
        #expect(item.notes == "서버 A")
        #expect(item.whenDate == day(2026, 12, 3, hour: 0))
        #expect(item.deadline == day(2026, 12, 5, hour: 0))
        #expect(item.priority == .high)
        #expect(item.group === g)
        #expect(item.tags?.map(\.name) == ["배포"])
        #expect(item.completedAt == nil)
        #expect(try context.fetch(FetchDescriptor<TodoItem>()).count == 1)
    }

    @Test func 지워진_그룹이면_미분류() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let g = TodoGroup()
        context.insert(g)
        try context.save()
        let id = g.persistentModelID
        context.delete(g)
        try context.save()
        var draft = QuickEntryDraft()
        draft.title = "할 일"
        draft.groupID = id
        let item = try #require(try draft.save(groups: [], calendar: testCalendar, in: context))
        #expect(item.group == nil)
    }

    @Test func 아무것도_고르지_않으면_날짜와_그룹_없음() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        var draft = QuickEntryDraft()
        draft.title = "할 일"
        let item = try #require(try draft.save(groups: [], calendar: testCalendar, in: context))
        #expect(item.whenDate == nil)
        #expect(item.deadline == nil)
        #expect(item.group == nil)
        #expect(item.priority == .none)
    }

    @Test func 실패하면_던진다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        var draft = QuickEntryDraft()
        draft.title = "A"
        #expect(throws: TestSaveError.self) {
            try draft.save(groups: [], calendar: testCalendar, in: context, commit: failingCommit)
        }
    }

    @Test func 실패하면_삽입을_되돌린다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let deploy = TodoTag()
        deploy.name = "배포"
        context.insert(deploy)
        try context.save()
        var draft = QuickEntryDraft()
        draft.title = "A"
        draft.tagText = "배포, 새태그"
        _ = try? draft.save(groups: [], calendar: testCalendar, in: context, commit: failingCommit)
        #expect(try context.fetch(FetchDescriptor<TodoItem>()).isEmpty)
        #expect(try context.fetch(FetchDescriptor<TodoTag>()).map(\.name) == ["배포"])
        // 다시 ↩: 할 일이 두 개 생기지 않는다
        let item = try #require(try draft.save(groups: [], calendar: testCalendar, in: context))
        #expect(try context.fetch(FetchDescriptor<TodoItem>()).count == 1)
        #expect(Set((item.tags ?? []).map(\.name)) == ["배포", "새태그"])
        #expect(Set(try context.fetch(FetchDescriptor<TodoTag>()).map(\.name)) == ["배포", "새태그"])
    }
}
