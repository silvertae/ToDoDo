import Foundation

/// 달력에서 방향키로 커서를 옮기는 방향
enum CalendarMove {
    case left, right, up, down
}

/// 월 달력의 칸 배치와 커서 이동 규칙. 화면(MonthCalendarView)은 이 결과대로 그리기만 한다.
/// 계산에는 sundayFirst로 만든 캘린더(한 주가 일요일부터)를 넘긴다.
enum MonthGrid {
    /// 요일 머리줄 (일요일부터)
    static let weekdayLabels: [String] = ["일", "월", "화", "수", "목", "금", "토"]

    /// 넘겨받은 캘린더의 복사본에서 한 주의 시작만 일요일(1)로 바꾼다. 시간대는 그대로.
    static func sundayFirst(_ calendar: Calendar) -> Calendar {
        // Calendar는 값 타입(struct)이라 var에 담아 바꾸면 원본은 그대로다.
        var copy = calendar
        copy.firstWeekday = 1
        return copy
    }

    /// 그달 1일 0시
    static func startOfMonth(_ date: Date, calendar: Calendar) -> Date {
        let parts = calendar.dateComponents([.year, .month], from: date)
        return calendar.date(from: parts) ?? calendar.startOfDay(for: date)
    }

    /// n달 앞(음수면 뒤)의 그달 1일 0시
    static func addMonths(_ n: Int, to month: Date, calendar: Calendar) -> Date {
        // 먼저 1일로 맞춘 뒤 더해야 1월 31일 + 1달이 3월로 넘어가지 않는다.
        let start = startOfMonth(month, calendar: calendar)
        let moved = calendar.date(byAdding: .month, value: n, to: start) ?? start
        return startOfMonth(moved, calendar: calendar)
    }

    /// 커서를 n달(음수면 뒤로) 옮긴다. 같은 '일'로, 그달에 없는 날이면 그달 마지막 날
    /// (예: 1월 31일 + 1달 → 2월 28일, 윤년이면 29일). 결과는 그날 0시.
    static func cursorMovingMonths(_ n: Int, from cursor: Date, calendar: Calendar) -> Date {
        let start = calendar.startOfDay(for: cursor)
        // Foundation의 달 더하기는 없는 날을 그달 마지막 날로 맞춘다 (테스트로 확인).
        return calendar.date(byAdding: .month, value: n, to: start) ?? start
    }

    /// 항상 42칸(6주 × 7일). 그달이 아닌 칸은 nil, 날짜 칸은 그날 0시.
    /// 칸 수가 고정이라 4줄·5줄 달에서도 달력 높이가 바뀌지 않는다.
    static func cells(month: Date, calendar: Calendar) -> [Date?] {
        let first = startOfMonth(month, calendar: calendar)
        let weekday = calendar.component(.weekday, from: first)
        // 1일 앞의 빈칸 수
        let leading = (weekday - calendar.firstWeekday + 7) % 7
        let dayCount = calendar.range(of: .day, in: .month, for: first)?.count ?? 30

        var result: [Date?] = Array(repeating: nil, count: 42)
        for offset in 0..<dayCount {
            result[leading + offset] = calendar.date(byAdding: .day, value: offset, to: first)
        }
        return result
    }

    /// "2026년 12월". 로케일 포맷 차이가 없도록 연·월 숫자로 직접 조립한다.
    static func title(month: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.year, .month], from: month)
        return "\(parts.year ?? 0)년 \(parts.month ?? 0)월"
    }

    /// 방향키 이동: ←/→ 하루, ↑/↓ 일주일. 결과는 그날 0시.
    static func move(_ cursor: Date, _ move: CalendarMove, calendar: Calendar) -> Date {
        let days: Int
        switch move {
        case .left: days = -1
        case .right: days = 1
        case .up: days = -7
        case .down: days = 7
        }
        let start = calendar.startOfDay(for: cursor)
        return calendar.date(byAdding: .day, value: days, to: start) ?? start
    }
}
