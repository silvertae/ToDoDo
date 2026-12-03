import Testing
import Foundation
import SwiftData
@testable import ToDoDo

@MainActor
struct KeyboardNavigationTests {
    // 컨테이너를 함께 돌려줘 테스트가 끝날 때까지 살려 둔다
    private func ids() throws -> (ModelContainer, [PersistentIdentifier]) {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let items = (0..<3).map { _ in TodoItem() }
        items.forEach { context.insert($0) }
        try context.save()  // 저장 전 임시 ID는 저장하면 바뀐다
        return (container, items.map(\.persistentModelID))
    }

    @Test func 아래로_선택없음이면_첫줄() throws {
        let (c, o) = try ids(); _ = c
        #expect(KeyboardNavigation.next(after: nil, in: o) == o[0])
    }

    @Test func 아래로_마지막이면_그대로() throws {
        let (c, o) = try ids(); _ = c
        #expect(KeyboardNavigation.next(after: o[2], in: o) == o[2])
        #expect(KeyboardNavigation.next(after: o[0], in: o) == o[1])
    }

    @Test func 위로_선택없음이면_마지막줄() throws {
        let (c, o) = try ids(); _ = c
        #expect(KeyboardNavigation.previous(before: nil, in: o) == o[2])
        #expect(KeyboardNavigation.previous(before: o[0], in: o) == o[0])
        #expect(KeyboardNavigation.previous(before: o[2], in: o) == o[1])
    }

    @Test func 빠지면_다음줄_없으면_이전줄() throws {
        let (c, o) = try ids(); _ = c
        #expect(KeyboardNavigation.selectionAfterRemoving(o[1], from: o) == o[2])
        #expect(KeyboardNavigation.selectionAfterRemoving(o[2], from: o) == o[1])
        #expect(KeyboardNavigation.selectionAfterRemoving(o[0], from: [o[0]]) == nil)
    }

    @Test func 빈_목록은_nil() {
        #expect(KeyboardNavigation.next(after: nil, in: []) == nil)
        #expect(KeyboardNavigation.previous(before: nil, in: []) == nil)
    }

    // MARK: - 목록을 바꾼 뒤의 선택

    @Test func 목록에_있으면_유지() throws {
        let (c, o) = try ids(); _ = c
        #expect(KeyboardNavigation.selectionAfterListChange(o[1], in: o) == o[1])
    }

    @Test func 없으면_해제() throws {
        let (c, o) = try ids(); _ = c
        #expect(KeyboardNavigation.selectionAfterListChange(o[2], in: [o[0], o[1]]) == nil)
        #expect(KeyboardNavigation.selectionAfterListChange(o[0], in: []) == nil)
    }

    @Test func 선택이_없으면_nil() throws {
        let (c, o) = try ids(); _ = c
        #expect(KeyboardNavigation.selectionAfterListChange(nil, in: o) == nil)
    }

    // MARK: - 선택이 지금 목록에 보이는가 (할 일 메뉴 단축키를 켤지)

    @Test func 보이면_true_없거나_선택없으면_false() throws {
        let (c, o) = try ids(); _ = c
        #expect(KeyboardNavigation.isVisible(o[1], in: o))
        #expect(!KeyboardNavigation.isVisible(o[2], in: [o[0], o[1]]))
        #expect(!KeyboardNavigation.isVisible(nil, in: o))
    }
}
