import SwiftData

/// 편집 카드는 선택된 할 일과 카드를 연 목록에 속한다.
struct InlineTaskEditor: Equatable {
    let itemID: PersistentIdentifier
    let list: SidebarSelection
    let focusesTitle: Bool
    let revealsRow: Bool

    func isCurrent(selection: PersistentIdentifier?, list: SidebarSelection, visibleOrder: [PersistentIdentifier]) -> Bool {
        selection == itemID && list == self.list && visibleOrder.contains(itemID)
    }

    /// 편집 카드를 처음 열 때 세부사항 패널을 펼칠지 결정한다. 하위 할 일이 있을 때만 펼친다.
    static func showsDetailsInitially(for item: TodoItem) -> Bool {
        !(item.subtasks ?? []).isEmpty
    }
}
