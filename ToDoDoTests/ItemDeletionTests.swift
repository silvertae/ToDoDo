import Foundation
import SwiftData
import Testing
@testable import ToDoDo

@MainActor
struct ItemDeletionTests {
    @Test func 휴지통으로_옮겼다가_같은_할_일을_복원한다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let item = TodoItem()
        let group = TodoGroup()
        let tag = TodoTag()
        let subtask = Subtask()
        context.insert(item)
        item.title = "복원 확인"
        item.group = group
        item.tags = [tag]
        item.subtasks = [subtask]
        item.completedAt = Date()
        try context.save()
        let id = item.persistentModelID

        #expect(ItemDeletion.moveToTrash(item, in: context))
        let rules = ListRules(today: .now, calendar: testCalendar)
        #expect(rules.items(for: .trash, from: [item]) == [item])
        #expect(rules.items(for: .logbook, from: [item]).isEmpty)
        #expect(SearchMatcher.items(matching: "복원", in: [item]).isEmpty)
        #expect(ItemDeletion.restore(item, in: context))
        #expect(item.persistentModelID == id)
        #expect(item.group === group)
        #expect(item.tags == [tag])
        #expect(item.subtasks == [subtask])
        #expect(rules.items(for: .logbook, from: [item]) == [item])
    }

    @Test func 비우면_휴지통_항목과_그_항목만_쓰던_태그를_제거한다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let active = TodoItem()
        let trashed = TodoItem()
        let shared = TodoTag()
        let orphan = TodoTag()
        let subtask = Subtask()
        context.insert(active)
        context.insert(trashed)
        active.tags = [shared]
        trashed.tags = [shared, orphan]
        trashed.subtasks = [subtask]
        try context.save()

        #expect(ItemDeletion.moveToTrash(trashed, in: context))
        #expect(try context.fetchCount(FetchDescriptor<TodoItem>()) == 2)
        #expect(ItemDeletion.emptyTrash(in: context))
        #expect(try context.fetch(FetchDescriptor<TodoItem>()) == [active])
        #expect(try context.fetch(FetchDescriptor<TodoTag>()) == [shared])
        #expect(try context.fetchCount(FetchDescriptor<Subtask>()) == 0)
    }

    @Test func 저장_실패_후_자동_저장이_삭제를_확정하지_않는다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let item = TodoItem()
        context.insert(item)
        try context.save()

        #expect(!ItemDeletion.moveToTrash(item, in: context, commit: failingCommit))
        #expect(item.deletedAt == nil)
        #expect(ItemDeletion.moveToTrash(item, in: context))
        #expect(!ItemDeletion.restore(item, in: context, commit: failingCommit))
        #expect(item.deletedAt != nil)
        #expect(!ItemDeletion.emptyTrash(in: context, commit: failingCommit))
        try context.save()
        let persisted = try ModelContext(container).fetch(FetchDescriptor<TodoItem>())
        #expect(persisted.count == 1)
        #expect(persisted.first?.deletedAt != nil)
    }
}
