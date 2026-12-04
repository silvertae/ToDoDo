import CoreGraphics
import Foundation
import SwiftData
import Testing
@testable import ToDoDo

@MainActor
struct TaskGroupDropTests {
    @Test func 보이는_그룹_위에_놓은_미분류_할일이_그룹으로_이동한다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let item = TodoItem()
        item.manualOrder = 2
        let group = TodoGroup()
        context.insert(item)
        context.insert(group)
        try context.save()

        let state = AppState()
        let id = group.persistentModelID
        state.sidebarDropBounds = CGRect(x: 0, y: 20, width: 200, height: 100)
        state.sidebarGroupFrames[id] = CGRect(x: 8, y: 10, width: 184, height: 28)
        #expect(state.groupDropTarget(at: CGPoint(x: 50, y: 15)) == nil)
        let target = try #require(state.groupDropTarget(at: CGPoint(x: 50, y: 30)))
        #expect(state.moveDroppedTask(item.persistentModelID, to: target, in: context))
        #expect(item.group === group)
        #expect(item.manualOrder == nil)
    }

    @Test func 그룹_이동_저장에_실패하면_원래_위치로_돌아간다() throws {
        enum Failure: Error { case save }
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let item = TodoItem()
        item.manualOrder = 2
        let group = TodoGroup()
        context.insert(item)
        context.insert(group)
        try context.save()

        let state = AppState()
        #expect(!state.moveDroppedTask(item.persistentModelID, to: group.persistentModelID,
                                       in: context, commit: { _ in throw Failure.save }))
        #expect(item.group == nil)
        #expect(item.manualOrder == 2)
    }
}
