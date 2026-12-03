import Testing
import Foundation
import SwiftData
@testable import ToDoDo

@MainActor
struct TitleEditingTests {
    @Test func 앞뒤_공백을_잘라_저장한다() {
        let item = TodoItem()
        item.title = "원래"
        #expect(TitleEditing.rename(item, to: "  새 제목 \n"))
        #expect(item.title == "새 제목")
    }

    @Test func 빈_제목이면_원래대로() {
        let item = TodoItem()
        item.title = "원래"
        #expect(!TitleEditing.rename(item, to: ""))
        #expect(!TitleEditing.rename(item, to: "   \n "))
        #expect(item.title == "원래")
    }

    @Test func 같은_제목이면_바꾸지_않는다() {
        let item = TodoItem()
        item.title = "같음"
        #expect(!TitleEditing.rename(item, to: " 같음 "))
        #expect(item.title == "같음")
    }

    @Test func 선택된_줄의_제목_클릭은_편집_시작() {
        #expect(TitleEditing.clickAction(rowIsSelected: true) == .startEditing)
    }

    @Test func 선택_안_된_줄의_제목_클릭은_선택만() {
        #expect(TitleEditing.clickAction(rowIsSelected: false) == .select)
    }

    @Test func AppState로_이름을_바꾸면_저장된다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let state = AppState(today: day(2026, 12, 3))
        let item = TodoItem()
        item.title = "원래"
        context.insert(item)
        try context.save()
        state.renameItem(item, to: " 고친 제목 ", in: context)
        #expect(item.title == "고친 제목")
        #expect(!context.hasChanges)
    }

    @Test func AppState로_공백만_넣으면_원래_제목_유지() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let state = AppState(today: day(2026, 12, 3))
        let item = TodoItem()
        item.title = "원래"
        context.insert(item)
        try context.save()
        state.renameItem(item, to: "  \n ", in: context)
        state.renameItem(item, to: "", in: context)
        #expect(item.title == "원래")
        #expect(!context.hasChanges)
    }

    @Test func AppState로_여러_줄_입력의_앞뒤_줄바꿈도_잘린다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let state = AppState(today: day(2026, 12, 3))
        let item = TodoItem()
        item.title = "원래"
        context.insert(item)
        try context.save()
        state.renameItem(item, to: "\n  상세에서 고침\t\n", in: context)
        #expect(item.title == "상세에서 고침")
        #expect(!context.hasChanges)
    }

    @Test func 편집_중_표시는_한_줄만() {
        let state = AppState(today: day(2026, 12, 3))
        #expect(!state.isEditingListTitle)
        let item = TodoItem()
        state.editingTitleItemID = item.persistentModelID
        #expect(state.isEditingListTitle)
    }
}
