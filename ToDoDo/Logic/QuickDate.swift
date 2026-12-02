import Foundation

/// 날짜 선택의 빠른 버튼 ("오늘", "내일").
/// CaseIterable: allCases로 모든 경우를 돌며 버튼을 만들 수 있다.
enum QuickDate: CaseIterable {
    case today, tomorrow

    var label: String {
        switch self {
        case .today: return "오늘"
        case .tomorrow: return "내일"
        }
    }

    /// 그날 0시
    func date(today: Date, calendar: Calendar) -> Date {
        let start = calendar.startOfDay(for: today)
        switch self {
        case .today: return start
        case .tomorrow: return calendar.date(byAdding: .day, value: 1, to: start) ?? start
        }
    }
}

/// 달력에서 고른 값(시각이 섞여 있을 수 있음)을 저장 전에 그날 0시로 맞춘다.
enum DayNormalizer {
    static func startOfDay(_ date: Date, calendar: Calendar) -> Date {
        calendar.startOfDay(for: date)
    }
}
