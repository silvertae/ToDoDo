import Testing
@testable import ToDoDo

struct TaskReorderPreviewTests {
    @Test func 위로_끌면_삽입_경계부터_원래_행_앞까지_아래로_밀린다() throws {
        let preview = try #require(TaskReorderPreview(sourceIndex: 3, targetIndex: 1, placement: .before))
        #expect(preview.insertionIndex == 1)
        #expect((0...4).map { preview.shift(for: $0) } == [0, 1, 1, 0, 0])
        #expect(!preview.movesDown)
    }

    @Test func 아래로_끌면_원래_행_다음부터_삽입_경계까지_위로_밀린다() throws {
        let preview = try #require(TaskReorderPreview(sourceIndex: 1, targetIndex: 3, placement: .after))
        #expect(preview.insertionIndex == 4)
        #expect((0...4).map { preview.shift(for: $0) } == [0, 0, -1, -1, 0])
        #expect(preview.movesDown)
    }

    @Test func 원래_자리와_같은_경계에는_미리보기가_없다() {
        #expect(TaskReorderPreview(sourceIndex: 2, targetIndex: 1, placement: .after) == nil)
        #expect(TaskReorderPreview(sourceIndex: 2, targetIndex: 3, placement: .before) == nil)
        #expect(TaskReorderPreview(sourceIndex: 2, targetIndex: 2, placement: .after) == nil)
    }
}
