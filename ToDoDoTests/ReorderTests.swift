import Testing
import SwiftData
@testable import ToDoDo

@MainActor
struct ReorderTests {
    private func makeGroups(_ context: ModelContext) -> [TodoGroup] {
        ["A", "B", "C"].enumerated().map { index, name in
            let g = TodoGroup()
            g.name = name
            g.order = index
            context.insert(g)
            return g
        }
    }

    @Test func 세번째를_맨_앞으로() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let groups = makeGroups(container.mainContext)
        Reorder.move(groups, fromOffsets: [2], toOffset: 0)
        let sorted = groups.sorted { $0.order < $1.order }
        #expect(sorted.map(\.name) == ["C", "A", "B"])
        #expect(sorted.map(\.order) == [0, 1, 2])
    }

    @Test func 첫번째를_맨_뒤로() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let groups = makeGroups(container.mainContext)
        Reorder.move(groups, fromOffsets: [0], toOffset: 3)
        let sorted = groups.sorted { $0.order < $1.order }
        #expect(sorted.map(\.name) == ["B", "C", "A"])
        #expect(sorted.map(\.order) == [0, 1, 2])
    }
}
