import SwiftData

/// 편집 카드는 선택된 할 일과 카드를 연 목록에 속한다.
struct InlineTaskEditor: Equatable {
    let itemID: PersistentIdentifier
    let list: SidebarSelection
    let focusesTitle: Bool
    let revealsRow: Bool
    var startsCompact = false

    func isCurrent(selection: PersistentIdentifier?, list: SidebarSelection, visibleOrder: [PersistentIdentifier]) -> Bool {
        selection == itemID && list == self.list && visibleOrder.contains(itemID)
    }
}
