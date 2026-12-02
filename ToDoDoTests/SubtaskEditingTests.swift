import Testing
import SwiftData
@testable import ToDoDo

@MainActor
struct SubtaskEditingTests {
    @Test func 빈_제목은_추가하지_않는다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let item = TodoItem()
        context.insert(item)
        #expect(SubtaskEditing.add(title: "  ", to: item, in: context) == nil)
        #expect((item.subtasks ?? []).count == 0)
    }

    @Test func 추가하면_맨_뒤_순서() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let item = TodoItem()
        context.insert(item)
        let a = try #require(SubtaskEditing.add(title: " 첫째 ", to: item, in: context))
        let b = try #require(SubtaskEditing.add(title: "둘째", to: item, in: context))
        let c = try #require(SubtaskEditing.add(title: "셋째", to: item, in: context))
        #expect([a.order, b.order, c.order] == [0, 1, 2])
        #expect(a.title == "첫째")
    }

    @Test func 이름을_비우면_하위_할일이_지워진다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let item = TodoItem()
        context.insert(item)
        let sub = try #require(SubtaskEditing.add(title: "할 일", to: item, in: context))
        SubtaskEditing.rename(sub, to: "   ", in: context)
        try context.save()
        #expect(try context.fetch(FetchDescriptor<Subtask>()).count == 0)
    }

    @Test func 이름_변경은_앞뒤_공백을_뺀다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let item = TodoItem()
        context.insert(item)
        let sub = try #require(SubtaskEditing.add(title: "할 일", to: item, in: context))
        SubtaskEditing.rename(sub, to: "  새 이름 ", in: context)
        #expect(sub.title == "새 이름")
    }
}
