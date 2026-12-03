import Testing
import Foundation
import SwiftData
@testable import ToDoDo

@MainActor
struct ItemDragTests {
    @Test func 끌기_문자열은_같은_식별자로_돌아온다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)  // 테스트가 끝날 때까지 살려 둔다
        let item = TodoItem()
        container.mainContext.insert(item)
        try container.mainContext.save()  // 저장 전 임시 ID는 저장하면 바뀐다
        let payload = ItemDrag.payload(for: item)
        #expect(ItemDrag.id(from: payload) == item.persistentModelID)
    }

    @Test func 그룹_끌기_문자열은_nil() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let group = TodoGroup()
        container.mainContext.insert(group)
        try container.mainContext.save()
        #expect(ItemDrag.id(from: GroupDrag.payload(for: group)) == nil)
    }

    @Test func 엉뚱한_문자열은_nil() {
        #expect(ItemDrag.id(from: "hello") == nil)
        #expect(ItemDrag.id(from: "todo-item:{broken") == nil)
    }
}
