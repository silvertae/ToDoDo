import SwiftData
import Testing
@testable import ToDoDo

@MainActor
struct InlineTaskEditorTests {
    @Test func 열려_있는_편집_카드는_같은_목록에서만_유지한다() {
        let id = TodoItem().persistentModelID
        let editor = InlineTaskEditor(itemID: id, list: .smart(.today), focusesTitle: true, revealsRow: false)

        #expect(editor.isCurrent(selection: id, list: .smart(.today), visibleOrder: [id]))
        #expect(!editor.isCurrent(selection: id, list: .smart(.upcoming), visibleOrder: [id]))
    }

    @Test func 선택이_바뀌거나_할_일이_목록에서_빠지면_카드를_닫는다() {
        let id = TodoItem().persistentModelID
        let next = TodoItem().persistentModelID
        let editor = InlineTaskEditor(itemID: id, list: .smart(.today), focusesTitle: true, revealsRow: false)

        #expect(!editor.isCurrent(selection: next, list: .smart(.today), visibleOrder: [id, next]))
        #expect(!editor.isCurrent(selection: id, list: .smart(.today), visibleOrder: []))
    }
}
