import Foundation

/// 마감·When 날짜를 화면에 보여줄 문구로 바꾼다.
/// 오늘 날짜(today)와 calendar는 밖에서 넣어 주므로 테스트하기 쉽다.
struct DueText {
    let today: Date
    let calendar: Calendar

    private let locale = Locale(identifier: "ko_KR")

    /// 목록 줄 오른쪽 문구: "오늘 마감" / "12/4 금 마감"
    func rowDeadline(_ deadline: Date) -> String {
        if daysFromToday(deadline) == 0 { return "오늘 마감" }
        return "\(deadline.formatted(slashStyle())) 마감"
    }

    /// 상세 패널 마감 문구: "12월 4일 (금) · D-2"
    func detailDeadline(_ deadline: Date) -> String {
        let n = daysFromToday(deadline)
        let dday: String
        if n == 0 { dday = "D-day" }
        else if n > 0 { dday = "D-\(n)" }
        else { dday = "D+\(-n)" }
        return "\(deadline.formatted(longStyle())) · \(dday)"
    }

    /// 상세 패널 When 문구: "오늘" / "내일" / "12월 5일 (토)"
    func detailWhen(_ when: Date) -> String {
        switch daysFromToday(when) {
        case 0: return "오늘"
        case 1: return "내일"
        default: return when.formatted(longStyle())
        }
    }

    /// 마감까지 2일 이하(지난 마감 포함)면 굵게 표시
    func isImminent(_ deadline: Date) -> Bool {
        daysFromToday(deadline) <= 2
    }

    // 오늘 0시 기준으로 며칠 남았는지 (지났으면 음수)
    private func daysFromToday(_ date: Date) -> Int {
        let from = calendar.startOfDay(for: today)
        let to = calendar.startOfDay(for: date)
        return calendar.dateComponents([.day], from: from, to: to).day ?? 0
    }

    // Verbatim 스타일: 주어진 틀 그대로 한국어 날짜를 만든다 (\(month: ...)는 값이 들어갈 자리)
    private func slashStyle() -> Date.VerbatimFormatStyle {
        Date.VerbatimFormatStyle(
            format: "\(month: .defaultDigits)/\(day: .defaultDigits) \(weekday: .abbreviated)",
            locale: locale, timeZone: calendar.timeZone, calendar: calendar)
    }

    private func longStyle() -> Date.VerbatimFormatStyle {
        Date.VerbatimFormatStyle(
            format: "\(month: .defaultDigits)월 \(day: .defaultDigits)일 (\(weekday: .abbreviated))",
            locale: locale, timeZone: calendar.timeZone, calendar: calendar)
    }
}
