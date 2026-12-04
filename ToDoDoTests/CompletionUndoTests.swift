import Foundation
import SwiftData
import Testing
@testable import ToDoDo

@MainActor
struct CompletionUndoTests {
    @Test func 완료와_체크를_최근_순서대로_되돌리고_다시_실행한다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let item = TodoItem()
        item.title = "할 일"
        context.insert(item)
        let subtask = try #require(SubtaskEditing.add(title: "체크", to: item, in: context))
        try context.save()
        let state = AppState()
        let manager = UndoManager()
        manager.groupsByEvent = false
        state.undoManager = manager

        manager.beginUndoGrouping()
        state.toggleChecklist(subtask, in: context)
        manager.endUndoGrouping()
        manager.beginUndoGrouping()
        state.toggleComplete(item, order: [item.persistentModelID], in: context)
        manager.endUndoGrouping()
        let completedAt = try #require(item.completedAt)

        state.undoToast = nil  // 토스트가 사라져도 편집 메뉴에서 되돌릴 수 있다.
        manager.undo()
        #expect(item.completedAt == nil)
        #expect(subtask.isDone)
        #expect(state.selectedItemID == item.persistentModelID)
        manager.undo()
        #expect(!subtask.isDone)
        manager.redo()
        #expect(subtask.isDone)
        manager.redo()
        #expect(item.completedAt == completedAt)
    }

    @Test func 체크를_저장하지_못하면_상태를_복원하고_기록하지_않는다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let item = TodoItem()
        context.insert(item)
        let subtask = try #require(SubtaskEditing.add(title: "체크", to: item, in: context))
        try context.save()
        let state = AppState()
        let manager = UndoManager()
        state.undoManager = manager
        state.commit = { _ in throw CocoaError(.fileWriteUnknown) }

        state.toggleChecklist(subtask, in: context)

        #expect(!subtask.isDone)
        #expect(!manager.canUndo)
        #expect(state.undoToast == nil)
    }
}
