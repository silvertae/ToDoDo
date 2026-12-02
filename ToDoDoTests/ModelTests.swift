import Foundation
import Testing
import SwiftData
@testable import ToDoDo

@MainActor
struct ModelTests {
    // 테스트마다 메모리에만 있는 컨테이너를 새로 만든다. 컨테이너가 먼저 해제되면 context가 죽으므로 테스트 안에서 변수로 붙잡아 둔다.
    private func makeContainer() throws -> ModelContainer {
        try AppSchema.makeContainer(inMemory: true)
    }

    @Test func 스키마_버전은_1_0_0() {
        #expect(SchemaV1.versionIdentifier == Schema.Version(1, 0, 0))
        #expect(AppMigrationPlan.schemas.count == 1)
    }

    @Test func 디스크_저장소를_다시_열어도_데이터가_남는다() throws {
        // 임시 폴더에 디스크 저장소를 만들고, 테스트가 끝나면 지운다.
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("test.store")

        do {
            let container = try AppSchema.makeContainer(url: url)
            let group = TodoGroup()
            group.name = "저장 확인"
            container.mainContext.insert(group)
            try container.mainContext.save()
        }  // 컨테이너 해제

        let reopened = try AppSchema.makeContainer(url: url)
        let groups = try reopened.mainContext.fetch(FetchDescriptor<TodoGroup>())
        #expect(groups.count == 1)
    }

    @Test func 빈_제목은_제목_없음으로_보인다() {
        let item = TodoItem()
        item.title = "   "
        #expect(item.displayTitle == "제목 없음")
    }

    @Test func 하위_할일_진행률과_순서() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let item = TodoItem()
        context.insert(item)
        for order in [2, 0, 1] {
            let sub = Subtask()
            sub.order = order
            sub.isDone = (order == 0)
            sub.item = item
            context.insert(sub)
        }
        #expect(item.sortedSubtasks.map(\.order) == [0, 1, 2])
        #expect(item.subtaskProgress.done == 1)
        #expect(item.subtaskProgress.total == 3)
    }

    @Test func 할일을_지우면_하위_할일도_지워진다() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let item = TodoItem()
        context.insert(item)
        for i in 0..<2 {
            let sub = Subtask()
            sub.order = i
            sub.item = item
            context.insert(sub)
        }
        try context.save()
        context.delete(item)
        try context.save()
        #expect(try context.fetch(FetchDescriptor<Subtask>()).count == 0)
    }

    @Test func 그룹을_지우면_할일은_미분류가_된다() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let group = TodoGroup()
        let item = TodoItem()
        context.insert(group)
        context.insert(item)
        item.group = group
        try context.save()
        context.delete(group)
        try context.save()
        let items = try context.fetch(FetchDescriptor<TodoItem>())
        #expect(items.count == 1)
        #expect(items.first?.group == nil)
    }

    @Test func 중요도_기본값은_없음() {
        #expect(TodoItem().priority == .none)
    }
}
