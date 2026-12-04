import SwiftData
import Testing
@testable import ToDoDo

@MainActor
struct TaskTagFilterTests {
    @Test func 현재_목록에서_쓰인_태그만_한_번씩_이름순으로_표시한다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let a = tag("a", in: context)
        let b = tag("b", in: context)
        _ = tag("c", in: context)
        let first = item([b, a], in: context)
        let second = item([b], in: context)
        try context.save()

        let options = TaskTagFilter.tags(in: [first, second])
        #expect(options.map(\.name) == ["a", "b"])
        #expect(options.map(\.id) == [a.persistentModelID, b.persistentModelID])
    }

    @Test func 일치하는_태그를_이름_대신_ID로_찾고_기존_순서를_유지한다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let selected = tag("동일", in: context)
        let other = tag("동일", in: context)
        let first = item([selected], in: context)
        let duplicateName = item([other], in: context)
        let last = item([selected, other], in: context)
        let untagged = item(nil, in: context)
        try context.save()

        let input = [last, untagged, duplicateName, first]
        #expect(TaskTagFilter.items(input, matching: selected.persistentModelID) == [last, first])
        #expect(TaskTagFilter.items(input, matching: nil) == input)
    }

    @Test func 결과가_비어도_선택한_태그는_남고_목록의_새_이름을_우선한다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let selected = tag("예전 이름", in: context)
        let task = item([selected], in: context)
        try context.save()
        let snapshot = TaskTagFilter.Option(selected)
        selected.name = "새 이름"

        #expect(TaskTagFilter.tags(in: [task], including: snapshot).map(\.name) == ["새 이름"])
        TagEditing.removeTag(selected, from: task, in: context)
        try context.save()
        #expect(TaskTagFilter.items([task], matching: snapshot.id).isEmpty)
        #expect(TaskTagFilter.tags(in: [], including: snapshot).map(\.name) == ["예전 이름"])
        #expect(TaskTagFilter.tags(in: [], including: snapshot).map(\.id) == [snapshot.id])
    }

    private func tag(_ name: String, in context: ModelContext) -> TodoTag {
        let tag = TodoTag()
        tag.name = name
        context.insert(tag)
        return tag
    }

    private func item(_ tags: [TodoTag]?, in context: ModelContext) -> TodoItem {
        let result = TodoItem()
        result.tags = tags
        context.insert(result)
        return result
    }
}
