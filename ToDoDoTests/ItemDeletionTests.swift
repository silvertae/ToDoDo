import Testing
import Foundation
import SwiftData
@testable import ToDoDo

@MainActor
struct ItemDeletionTests {
    @Test func 삭제_후_되살리면_모든_값이_같다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let group = TodoGroup()
        group.name = "일"
        context.insert(group)
        let item = TodoItem()
        context.insert(item)
        item.title = "보고서"
        item.notes = "메모"
        item.whenDate = day(2026, 12, 3, hour: 0)
        item.deadline = day(2026, 12, 5, hour: 0)
        item.priorityRaw = 2
        item.isPinned = true
        item.createdAt = day(2026, 11, 30)
        item.completedAt = day(2026, 12, 2, hour: 15)
        item.group = group
        TagEditing.addTag(named: "배포", to: item, existing: [], in: context)
        TagEditing.addTag(named: "UI", to: item, existing: try context.fetch(FetchDescriptor<TodoTag>()), in: context)
        for (i, title) in ["하나", "둘", "셋"].enumerated() {
            let sub = SubtaskEditing.add(title: title, to: item, in: context)
            sub?.isDone = (i == 1)
        }
        try context.save()
        let tagNamesBefore = item.sortedTags.map(\.name)

        let snapshot = try #require(ItemDeletion.delete(item, in: context))
        #expect(try context.fetch(FetchDescriptor<TodoItem>()).isEmpty)
        #expect(try context.fetch(FetchDescriptor<Subtask>()).isEmpty)

        let restored = ItemDeletion.restore(snapshot, groups: [group], in: context)
        #expect(restored.title == "보고서")
        #expect(restored.notes == "메모")
        #expect(restored.whenDate == day(2026, 12, 3, hour: 0))
        #expect(restored.deadline == day(2026, 12, 5, hour: 0))
        #expect(restored.priorityRaw == 2)
        #expect(restored.isPinned)
        #expect(restored.createdAt == day(2026, 11, 30))
        #expect(restored.completedAt == day(2026, 12, 2, hour: 15))
        #expect(restored.group?.persistentModelID == group.persistentModelID)
        #expect(restored.sortedTags.map(\.name) == tagNamesBefore)
        #expect(restored.sortedTags.count == 2)
        #expect(restored.sortedSubtasks.map(\.title) == ["하나", "둘", "셋"])
        #expect(restored.sortedSubtasks.map(\.isDone) == [false, true, false])
        #expect(restored.sortedSubtasks.map(\.order) == [0, 1, 2])
        #expect(!context.hasChanges)  // 저장까지 했다
    }

    @Test func 그룹이_지워졌으면_미분류로_되살림() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let group = TodoGroup()
        context.insert(group)
        let item = TodoItem()
        context.insert(item)
        item.group = group
        try context.save()
        let snapshot = try #require(ItemDeletion.delete(item, in: context))
        GroupEditing.delete(group, in: context)
        try context.save()
        let restored = ItemDeletion.restore(snapshot, groups: [], in: context)
        #expect(restored.group == nil)
    }

    @Test func 혼자_쓰던_태그는_삭제_후_되살리면_다시_생김() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let item = TodoItem()
        context.insert(item)
        TagEditing.addTag(named: "배포", to: item, existing: [], in: context)
        try context.save()
        #expect(try context.fetch(FetchDescriptor<TodoTag>()).count == 1)
        let snapshot = try #require(ItemDeletion.delete(item, in: context))
        #expect(try context.fetch(FetchDescriptor<TodoTag>()).count == 0)
        let restored = ItemDeletion.restore(snapshot, groups: [], in: context)
        let tags = try context.fetch(FetchDescriptor<TodoTag>())
        #expect(tags.count == 1)
        #expect(tags.first?.name == "배포")
        #expect(restored.sortedTags.map(\.name) == ["배포"])
    }

    @Test func 다른_할_일도_쓰는_태그는_남는다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let item = TodoItem()
        let other = TodoItem()
        context.insert(item)
        context.insert(other)
        let tag = try #require(TagEditing.addTag(named: "배포", to: item, existing: [], in: context))
        TagEditing.addTag(named: "배포", to: other, existing: [tag], in: context)
        try context.save()
        let snapshot = try #require(ItemDeletion.delete(item, in: context))
        #expect(try context.fetch(FetchDescriptor<TodoTag>()).map(\.name) == ["배포"])
        #expect(other.sortedTags.map(\.name) == ["배포"])
        // 되살려도 남아 있던 태그를 다시 쓰고, 새로 만들지 않는다.
        let restored = ItemDeletion.restore(snapshot, groups: [], in: context)
        #expect(try context.fetch(FetchDescriptor<TodoTag>()).count == 1)
        #expect(restored.tags?.first === tag)
    }

    @Test func 저장이_실패하면_nil() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let item = TodoItem()
        context.insert(item)
        try context.save()
        #expect(ItemDeletion.delete(item, in: context, commit: failingCommit) == nil)
    }

    /// A·B가 "배포"를 같이 쓰고 A만 "UI"를 쓰는 준비
    private func makeSharedTags(in context: ModelContext) throws -> (a: TodoItem, b: TodoItem) {
        let a = TodoItem()
        let b = TodoItem()
        context.insert(a)
        context.insert(b)
        try TagEditing.addTags(from: "배포, UI", to: a, in: context)
        try TagEditing.addTags(from: "배포", to: b, in: context)
        try context.save()
        return (a, b)
    }

    @Test func 조회가_실패하면_태그_정리를_건너뛴다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let (a, b) = try makeSharedTags(in: context)
        ItemDeletion.delete(a, in: context, fetchItems: { _ in throw TestSaveError() })
        #expect(try context.fetch(FetchDescriptor<TodoItem>()).count == 1)
        #expect(try context.fetch(FetchDescriptor<TodoTag>()).map(\.name).sorted() == ["UI", "배포"])
        #expect(b.sortedTags.map(\.name) == ["배포"])
    }

    @Test func 조회가_성공하면_혼자_쓰던_태그만_지운다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let (a, b) = try makeSharedTags(in: context)
        ItemDeletion.delete(a, in: context)
        #expect(try context.fetch(FetchDescriptor<TodoTag>()).map(\.name) == ["배포"])
        #expect(b.sortedTags.map(\.name) == ["배포"])
    }

    @Test func 되살릴_때_태그_조회가_실패하면_태그를_만들지_않는다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let (a, _) = try makeSharedTags(in: context)
        let snapshot = try #require(ItemDeletion.delete(a, in: context))
        #expect(snapshot.tagNames.contains("배포"))
        ItemDeletion.restore(snapshot, groups: [], in: context, fetchTags: { _ in throw TestSaveError() })
        let deployTags = try context.fetch(FetchDescriptor<TodoTag>()).filter { $0.name == "배포" }
        #expect(deployTags.count == 1)
    }
}
