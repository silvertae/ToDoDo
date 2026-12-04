import Foundation

/// 할 일 하나에 대한 간단한 동작 규칙. 저장은 부르는 쪽(AppState)이 한다.
enum ItemActions {
    /// 미완료면 완료(시각 = now)로, 완료면 미완료로 바꾼다.
    /// 완료가 됐으면 그 시각을 돌려준다. 되돌리기에서 "같은 완료인지" 확인하는 데 쓴다.
    @discardableResult
    static func toggleComplete(_ item: TodoItem, now: Date) -> Date? {
        if item.completedAt == nil {
            item.completedAt = now
            return now
        } else {
            item.completedAt = nil
            return nil
        }
    }

    /// 완료 시각이 그때 그 값일 때만 완료를 취소한다. (그 사이 다시 완료됐으면 건드리지 않는다.)
    static func undoComplete(_ item: TodoItem, stamp: Date) {
        if item.completedAt == stamp {
            item.completedAt = nil
        }
    }

    /// When을 오늘 0시로 둔다.
    static func sendToToday(_ item: TodoItem, today: Date, calendar: Calendar) {
        setWhen(item, date: QuickDate.today.date(today: today, calendar: calendar), isSomeday: false)
    }

    static func setWhen(_ item: TodoItem, date: Date?, isSomeday: Bool) {
        item.isSomeday = isSomeday
        item.whenDate = isSomeday ? nil : date
    }

    /// 할 일을 다른 그룹(nil = 미분류)으로 옮긴다. 이미 그 그룹이면 아무것도 바꾸지 않고 false.
    static func moveToGroup(_ item: TodoItem, to group: TodoGroup?) -> Bool {
        // === : 같은 객체인지 비교 (둘 다 nil이어도 같은 것으로 본다)
        guard item.project != nil || item.group !== group else { return false }
        item.project = nil
        item.group = group
        item.manualOrder = nil
        return true
    }

    @discardableResult
    static func moveToProject(_ item: TodoItem, to project: TodoProject) -> Bool {
        guard item.project !== project else { return false }
        item.project = project
        item.group = project.group
        item.manualOrder = nil
        return true
    }

    static func togglePin(_ item: TodoItem) {
        item.isPinned.toggle()
        item.manualOrder = nil
    }
}
