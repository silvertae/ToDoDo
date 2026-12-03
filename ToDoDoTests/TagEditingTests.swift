import Testing
import SwiftData
@testable import ToDoDo

@MainActor
struct TagEditingTests {
    @Test func 이름을_정리한다() {
        #expect(TagEditing.normalizedName("  ##배포 ") == "배포")
        #expect(TagEditing.normalizedName(" # ") == nil)
        #expect(TagEditing.normalizedName("# #배포") == "배포")  // # 사이 공백도 걷는다
    }

    @Test func 대소문자가_달라도_기존_태그를_재사용한다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let item = TodoItem()
        context.insert(item)
        let ui = TodoTag()
        ui.name = "UI"
        context.insert(ui)
        _ = TagEditing.addTag(named: "ui", to: item, existing: [ui], in: context)
        try context.save()
        #expect(try context.fetch(FetchDescriptor<TodoTag>()).count == 1)
        #expect(item.tags?.map(\.name) == ["UI"])
    }

    @Test func 같은_태그를_두번_붙이지_않는다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let item = TodoItem()
        context.insert(item)
        let first = TagEditing.addTag(named: "배포", to: item, existing: [], in: context)
        let second = TagEditing.addTag(named: "배포", to: item, existing: [first].compactMap { $0 }, in: context)
        #expect(item.tags?.count == 1)
        #expect(first === second)
    }

    @Test func 새_이름이면_태그를_만든다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let item = TodoItem()
        context.insert(item)
        let a = TagEditing.addTag(named: "a", to: item, existing: [], in: context)
        try context.save()
        #expect(try context.fetch(FetchDescriptor<TodoTag>()).count == 1)
        _ = TagEditing.addTag(named: "b", to: item, existing: [a].compactMap { $0 }, in: context)
        try context.save()
        #expect(try context.fetch(FetchDescriptor<TodoTag>()).count == 2)
    }

    @Test func 마지막으로_쓰이던_태그를_떼면_태그가_지워진다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let item = TodoItem()
        context.insert(item)
        let tag = try #require(TagEditing.addTag(named: "배포", to: item, existing: [], in: context))
        TagEditing.removeTag(tag, from: item, in: context)
        try context.save()
        #expect(try context.fetch(FetchDescriptor<TodoTag>()).count == 0)
        #expect(item.tags?.isEmpty == true)
    }

    @Test func 다른_할일이_쓰는_태그는_남는다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let item1 = TodoItem()
        let item2 = TodoItem()
        context.insert(item1)
        context.insert(item2)
        let tag = try #require(TagEditing.addTag(named: "배포", to: item1, existing: [], in: context))
        _ = TagEditing.addTag(named: "배포", to: item2, existing: [tag], in: context)
        TagEditing.removeTag(tag, from: item1, in: context)
        try context.save()
        #expect(try context.fetch(FetchDescriptor<TodoTag>()).count == 1)
        #expect(item1.tags?.isEmpty == true)
        #expect(item2.tags?.count == 1)
    }

    @Test func 쉼표로_나눈_태그를_기존_태그와_합친다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let item = TodoItem()
        context.insert(item)
        let deploy = TodoTag()
        deploy.name = "DEPLOY"
        context.insert(deploy)
        try TagEditing.addTags(from: "deploy, 배포, 배포, ", to: item, in: context)
        try context.save()
        #expect(Set((item.tags ?? []).map(\.name)) == ["DEPLOY", "배포"])
        #expect(try context.fetch(FetchDescriptor<TodoTag>()).count == 2)
    }

    @Test func 조회가_실패하면_태그를_만들지_않는다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let item = TodoItem()
        context.insert(item)
        #expect(throws: TestSaveError.self) {
            try TagEditing.addTags(from: "배포, UI", to: item, in: context,
                                   fetchTags: { _ in throw TestSaveError() })
        }
        #expect((item.tags ?? []).isEmpty)
        #expect(try context.fetch(FetchDescriptor<TodoTag>()).isEmpty)
    }

    @Test func 새로_만든_태그만_돌려준다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let deploy = TodoTag()
        deploy.name = "배포"
        context.insert(deploy)
        try context.save()
        let item = TodoItem()
        context.insert(item)
        let created = try TagEditing.addTags(from: "배포, UI", to: item, in: context)
        #expect(created.map(\.name) == ["UI"])
    }
}
