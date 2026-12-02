import Testing
import Foundation
@testable import ToDoDo

@MainActor
struct DueTextTests {
    // 오늘 = 2026-12-02(수)
    let text = DueText(today: day(2026, 12, 2), calendar: testCalendar)

    @Test func 줄_마감_문구() {
        #expect(text.rowDeadline(day(2026, 12, 2)) == "오늘 마감")
        #expect(text.rowDeadline(day(2026, 12, 4)) == "12/4 금 마감")
    }

    @Test func 상세_마감_문구() {
        #expect(text.detailDeadline(day(2026, 12, 4)) == "12월 4일 (금) · D-2")
        #expect(text.detailDeadline(day(2026, 12, 2)) == "12월 2일 (수) · D-day")
        #expect(text.detailDeadline(day(2026, 11, 30)) == "11월 30일 (월) · D+2")
    }

    @Test func 상세_When_문구() {
        #expect(text.detailWhen(day(2026, 12, 2)) == "오늘")
        #expect(text.detailWhen(day(2026, 12, 3)) == "내일")
        #expect(text.detailWhen(day(2026, 12, 5)) == "12월 5일 (토)")
    }

    @Test func 임박_여부() {
        #expect(text.isImminent(day(2026, 12, 4)) == true)
        #expect(text.isImminent(day(2026, 12, 5)) == false)
        #expect(text.isImminent(day(2026, 11, 30)) == true)
    }
}
