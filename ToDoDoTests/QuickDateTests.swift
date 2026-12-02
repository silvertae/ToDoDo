import Testing
import Foundation
@testable import ToDoDo

struct QuickDateTests {
    private let t = day(2026, 12, 2, hour: 23)

    @Test func 오늘과_내일은_그날_0시() {
        #expect(QuickDate.today.date(today: t, calendar: testCalendar) == testCalendar.startOfDay(for: day(2026, 12, 2)))
        #expect(QuickDate.tomorrow.date(today: t, calendar: testCalendar) == testCalendar.startOfDay(for: day(2026, 12, 3)))
        #expect(QuickDate.today.label == "오늘")
        #expect(QuickDate.tomorrow.label == "내일")
    }

    @Test func 달력_값은_그날_0시로_맞춘다() {
        #expect(DayNormalizer.startOfDay(day(2026, 12, 9, hour: 23), calendar: testCalendar) == testCalendar.startOfDay(for: day(2026, 12, 9)))
    }

    @Test func 밤_11시에_고른_마감도_D_day가_흔들리지_않는다() {
        let deadline = DayNormalizer.startOfDay(day(2026, 12, 4, hour: 23), calendar: testCalendar)
        let text = DueText(today: day(2026, 12, 2, hour: 9), calendar: testCalendar)
        #expect(text.detailDeadline(deadline) == "12월 4일 (금) · D-2")
    }
}
