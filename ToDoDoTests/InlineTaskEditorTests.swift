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

    @Test func 하위_할_일이_없으면_세부사항을_접은_채로_연다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let item = TodoItem()
        item.title = "일반 할 일"
        item.deadline = day(2026, 12, 10)
        item.isPinned = true
        context.insert(item)

        #expect(!InlineTaskEditor.showsDetailsInitially(for: item))
    }

    @Test func 하위_할_일이_있으면_세부사항을_펼친_채로_연다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let item = TodoItem()
        item.title = "체크리스트 할 일"
        context.insert(item)
        _ = try #require(SubtaskEditing.add(title: "첫 단계", to: item, in: context))

        #expect(InlineTaskEditor.showsDetailsInitially(for: item))
    }
}
