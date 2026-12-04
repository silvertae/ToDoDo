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

    @Test func 스키마_버전은_5_0_0() {
        #expect(SchemaV1.versionIdentifier == Schema.Version(1, 0, 0))
        #expect(SchemaV2.versionIdentifier == Schema.Version(2, 0, 0))
        #expect(SchemaV3.versionIdentifier == Schema.Version(3, 0, 0))
        #expect(SchemaV4.versionIdentifier == Schema.Version(4, 0, 0))
        #expect(SchemaV5.versionIdentifier == Schema.Version(5, 0, 0))
        #expect(AppMigrationPlan.schemas.count == 5)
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

    @Test func 이전_저장소를_옮기고_휴지통_상태를_재실행_후에도_읽는다() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("migration.store")

        do {
            let schema = Schema(versionedSchema: SchemaV1.self)
            let v1 = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, url: url)])
            let item = SchemaV1.TodoItem()
            item.title = "기존 할 일"
            let group = SchemaV1.TodoGroup()
            group.name = "기존 그룹"
            let tag = SchemaV1.TodoTag()
            tag.name = "기존 태그"
            let subtask = SchemaV1.Subtask()
            subtask.title = "기존 하위 할 일"
            v1.mainContext.insert(item)
            item.group = group
            item.tags = [tag]
            item.subtasks = [subtask]
            try v1.mainContext.save()
        }

        do {
            let upgraded = try AppSchema.makeContainer(url: url)
            let item = try #require(upgraded.mainContext.fetch(FetchDescriptor<TodoItem>()).first)
            #expect(item.title == "기존 할 일")
            #expect(item.group?.name == "기존 그룹")
            #expect(item.tags?.map(\.name) == ["기존 태그"])
            #expect(item.subtasks?.map(\.title) == ["기존 하위 할 일"])
            #expect(item.deletedAt == nil)
            #expect(item.manualOrder == nil)
            #expect(ItemDeletion.moveToTrash(item, in: upgraded.mainContext))
        }
        let reopened = try AppSchema.makeContainer(url: url)
        let item = try #require(reopened.mainContext.fetch(FetchDescriptor<TodoItem>()).first)
        #expect(item.deletedAt != nil)
    }

    @Test func V2_휴지통을_옮기고_수동_순서를_다시_읽는다() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("v2.store")
        let trashedAt = Date(timeIntervalSince1970: 1000)

        do {
            let schema = Schema(versionedSchema: SchemaV2.self)
            let container = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, url: url)])
            let item = SchemaV2.TodoItem()
            item.title = "V2 할 일"
            item.deletedAt = trashedAt
            container.mainContext.insert(item)
            try container.mainContext.save()
        }

        do {
            let container = try AppSchema.makeContainer(url: url)
            let item = try #require(container.mainContext.fetch(FetchDescriptor<TodoItem>()).first)
            #expect(item.title == "V2 할 일")
            #expect(item.deletedAt == trashedAt)
            #expect(item.manualOrder == nil)
            item.manualOrder = 2
            try container.mainContext.save()
        }

        let reopened = try AppSchema.makeContainer(url: url)
        let item = try #require(reopened.mainContext.fetch(FetchDescriptor<TodoItem>()).first)
        #expect(item.manualOrder == 2)
    }

    @Test func V3_그룹_순서를_보존하고_목록별_순서를_다시_읽는다() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("v3.store")

        do {
            let schema = Schema(versionedSchema: SchemaV3.self)
            let container = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, url: url)])
            let item = SchemaV3.TodoItem()
            item.manualOrder = 7
            container.mainContext.insert(item)
            try container.mainContext.save()
        }

        let scope = TaskListOrder.today(pinned: false)
        do {
            let container = try AppSchema.makeContainer(url: url)
            let item = try #require(container.mainContext.fetch(FetchDescriptor<TodoItem>()).first)
            #expect(item.manualOrder == 7)
            #expect(scope.rank(item) == nil)
            try scope.setRank(2, on: item)
            try container.mainContext.save()
        }

        let reopened = try AppSchema.makeContainer(url: url)
        let item = try #require(reopened.mainContext.fetch(FetchDescriptor<TodoItem>()).first)
        #expect(scope.rank(item) == 2)
        #expect(item.manualOrder == 7)
    }

    @Test func V4_저장소의_일정과_관계와_목록_순서를_보존한다() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("v4.store")
        let when = day(2026, 12, 2)
        let deadline = day(2026, 12, 9)
        do {
            let schema = Schema(versionedSchema: SchemaV4.self)
            let container = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, url: url)])
            let group = SchemaV4.TodoGroup()
            group.name = "기존 그룹"
            let tag = SchemaV4.TodoTag()
            tag.name = "기존 태그"
            let subtask = SchemaV4.Subtask()
            subtask.title = "기존 하위 할 일"
            let item = SchemaV4.TodoItem()
            container.mainContext.insert(item)
            item.title = "기존 할 일"
            item.group = group
            item.tags = [tag]
            item.subtasks = [subtask]
            item.whenDate = when
            item.deadline = deadline
            item.manualOrder = 7
            item.listOrders = Data(#"{"today/false":2}"#.utf8)
            try container.mainContext.save()
        }

        let reopened = try AppSchema.makeContainer(url: url)
        let item = try #require(reopened.mainContext.fetch(FetchDescriptor<TodoItem>()).first)
        #expect(item.title == "기존 할 일")
        #expect(item.group?.name == "기존 그룹")
        #expect(item.tags?.map(\.name) == ["기존 태그"])
        #expect(item.subtasks?.map(\.title) == ["기존 하위 할 일"])
        #expect(item.whenDate == when)
        #expect(item.deadline == deadline)
        #expect(item.manualOrder == 7)
        #expect(TaskListOrder.today(pinned: false).rank(item) == 2)
        #expect(!item.isSomeday)
        #expect(item.project == nil)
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
