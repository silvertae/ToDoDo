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
        item.whenDate = QuickDate.today.date(today: today, calendar: calendar)
    }

    static func togglePin(_ item: TodoItem) {
        item.isPinned.toggle()
    }
}
