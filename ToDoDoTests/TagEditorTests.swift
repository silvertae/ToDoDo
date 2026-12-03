import Testing
import SwiftData
@testable import ToDoDo

@MainActor
struct TagEditorTests {
    @Test func 쉼표로_나눈_이름을_모두_붙이고_중복은_하나로() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let item = TodoItem()
        context.insert(item)
        try TagEditing.addTags(from: "a, b, A, ", to: item, in: context)
        #expect(try context.fetch(FetchDescriptor<TodoTag>()).count == 2)
        #expect(item.sortedTags.map(\.name) == ["a", "b"])
    }

    @Test func 저장된_기존_태그를_재사용한다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let item = TodoItem()
        context.insert(item)
        let deploy = TodoTag()
        deploy.name = "배포"
        context.insert(deploy)
        try context.save()
        try TagEditing.addTags(from: "#배포", to: item, in: context)
        try TagEditing.addTags(from: "  배포", to: item, in: context)
        #expect(try context.fetch(FetchDescriptor<TodoTag>()).count == 1)
        #expect(item.tags?.count == 1)
    }

    @Test func 빈_입력은_아무것도_하지_않는다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let item = TodoItem()
        context.insert(item)
        try TagEditing.addTags(from: " , # ,", to: item, in: context)
        #expect(try context.fetch(FetchDescriptor<TodoTag>()).isEmpty)
        #expect((item.tags ?? []).isEmpty)
    }
}
