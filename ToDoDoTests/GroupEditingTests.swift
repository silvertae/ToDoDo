import Testing
import Foundation
import SwiftData
@testable import ToDoDo

@MainActor
struct GroupEditingTests {
    private func makeGroup(_ color: GroupColor, order: Int, in context: ModelContext) -> TodoGroup {
        let g = TodoGroup()
        g.color = color
        g.order = order
        context.insert(g)
        return g
    }

    @Test func 새_그룹은_맨_뒤_순서와_안_쓰는_첫_색() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let existing = [makeGroup(.lavender, order: 0, in: context), makeGroup(.blue, order: 1, in: context)]
        let group = GroupEditing.makeGroup(existing: existing, in: context)
        #expect(group.name == "새 그룹")
        #expect(group.order == 2)
        #expect(group.color == .teal)
    }

    @Test func 색을_다_쓰면_돌아가며_고른다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let existing = GroupColor.allCases.enumerated().map { makeGroup($1, order: $0, in: context) }
        let group = GroupEditing.makeGroup(existing: existing, in: context)
        #expect(group.color == GroupColor.allCases[8 % 8])
        #expect(group.order == 8)
    }

    @Test func 빈_이름으로_바꾸면_이전_이름_유지() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let group = GroupEditing.makeGroup(existing: [], in: container.mainContext)
        group.name = "업무"
        GroupEditing.rename(group, to: "   ")
        #expect(group.name == "업무")
        GroupEditing.rename(group, to: "  집  ")
        #expect(group.name == "집")
    }

    @Test func 그룹을_지워도_할일은_미분류로_남는다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let group = GroupEditing.makeGroup(existing: [], in: context)
        let item = TodoItem()
        context.insert(item)
        item.group = group
        try context.save()
        GroupEditing.delete(group, in: context)
        try context.save()
        let groups = try context.fetch(FetchDescriptor<TodoGroup>())
        let items = try context.fetch(FetchDescriptor<TodoItem>())
        #expect(groups.isEmpty)
        #expect(items.count == 1)
        #expect(items[0].group == nil)
    }
}
