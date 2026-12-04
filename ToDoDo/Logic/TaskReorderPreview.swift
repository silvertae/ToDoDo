/// 드래그 중에는 기존 행의 위치를 드롭 기준으로 쓰고, 그 위에 보이는 행만 이동한다.
struct TaskReorderPreview: Equatable {
    let sourceIndex: Int
    let insertionIndex: Int

    init?(sourceIndex: Int, targetIndex: Int, placement: TaskReorder.Placement) {
        let insertionIndex = placement == .before ? targetIndex : targetIndex + 1
        guard insertionIndex != sourceIndex, insertionIndex != sourceIndex + 1 else { return nil }
        self.sourceIndex = sourceIndex
        self.insertionIndex = insertionIndex
    }

    var movesDown: Bool { insertionIndex > sourceIndex }

    func shift(for index: Int) -> Int {
        if movesDown, sourceIndex < index, index < insertionIndex { return -1 }
        if !movesDown, insertionIndex <= index, index < sourceIndex { return 1 }
        return 0
    }
}
