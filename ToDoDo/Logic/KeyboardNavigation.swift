import Foundation
import SwiftData

/// ↑↓ 키로 선택을 옮기는 규칙. order는 화면에 보이는 줄 순서다.
enum KeyboardNavigation {
    /// 선택이 없거나 목록에 없으면 첫 줄, 마지막 줄이면 그대로, 목록이 비면 nil
    static func next(after current: PersistentIdentifier?, in order: [PersistentIdentifier]) -> PersistentIdentifier? {
        guard let first = order.first else { return nil }
        guard let current, let index = order.firstIndex(of: current) else { return first }
        return order[min(index + 1, order.count - 1)]
    }

    /// 선택이 없거나 목록에 없으면 마지막 줄, 첫 줄이면 그대로, 목록이 비면 nil
    static func previous(before current: PersistentIdentifier?, in order: [PersistentIdentifier]) -> PersistentIdentifier? {
        guard let last = order.last else { return nil }
        guard let current, let index = order.firstIndex(of: current) else { return last }
        return order[max(index - 1, 0)]
    }

    /// 줄이 빠진 뒤 선택할 줄. order는 빠지기 전 순서다. 다음 줄, 없으면 이전 줄, 없으면 nil
    static func selectionAfterRemoving(_ removed: PersistentIdentifier, from order: [PersistentIdentifier]) -> PersistentIdentifier? {
        guard let index = order.firstIndex(of: removed) else { return nil }
        if index + 1 < order.count { return order[index + 1] }
        if index > 0 { return order[index - 1] }
        return nil
    }

    /// 목록(사이드바)을 바꾼 뒤의 선택. order는 새 목록에 보이는 줄 순서다.
    /// 새 목록에 보이면 그대로, 아니면 nil (보이지 않는 할 일을 단축키가 고치지 않게)
    static func selectionAfterListChange(_ current: PersistentIdentifier?, in order: [PersistentIdentifier]) -> PersistentIdentifier? {
        isVisible(current, in: order) ? current : nil
    }

    /// 선택이 지금 목록에 보이는가. 할 일 메뉴 단축키(⌘T·⌘D·⌘P·⌘⇧M)는 이때만 켠다.
    static func isVisible(_ current: PersistentIdentifier?, in order: [PersistentIdentifier]) -> Bool {
        guard let current else { return false }
        return order.contains(current)
    }
}
