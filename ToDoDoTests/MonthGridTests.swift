import Testing
import Foundation
@testable import ToDoDo

@Suite
@MainActor
struct MonthGridTests {
    private let cal = MonthGrid.sundayFirst(testCalendar)

    /// 그날 0시
    private func d0(_ y: Int, _ m: Int, _ d: Int) -> Date {
        testCalendar.startOfDay(for: day(y, m, d))
    }

    @Test func cells_alwaysFortyTwo() {
        for month in [d0(2026, 2, 1), d0(2026, 8, 1), d0(2026, 12, 1)] {
            #expect(MonthGrid.cells(month: month, calendar: cal).count == 42)
        }
    }

    @Test func cells_december2026_startsTuesday() {
        let cells = MonthGrid.cells(month: d0(2026, 12, 15), calendar: cal)
        #expect(cells[0] == nil)
        #expect(cells[1] == nil)
        #expect(cells[2] == d0(2026, 12, 1))
        #expect(cells[32] == d0(2026, 12, 31))
        #expect(cells[33...].allSatisfy { $0 == nil })
        #expect(cells.compactMap { $0 }.count == 31)
    }

    @Test func cells_february2026_fourRows() {
        let cells = MonthGrid.cells(month: d0(2026, 2, 1), calendar: cal)
        #expect(cells[0] == d0(2026, 2, 1))
        #expect(cells[27] == d0(2026, 2, 28))
        #expect(cells[28...].allSatisfy { $0 == nil })
    }

    @Test func cells_august2026_sixRows() {
        let cells = MonthGrid.cells(month: d0(2026, 8, 1), calendar: cal)
        #expect(cells[6] == d0(2026, 8, 1))
        #expect(cells[36] == d0(2026, 8, 31))
    }

    @Test func sundayFirst_ignoresSystemSetting() {
        var monday = testCalendar
        monday.firstWeekday = 2
        let cells = MonthGrid.cells(month: d0(2026, 12, 1), calendar: MonthGrid.sundayFirst(monday))
        #expect(cells[2] == d0(2026, 12, 1))
    }

    @Test func move_crossesMonth() {
        #expect(MonthGrid.move(d0(2026, 12, 1), .left, calendar: cal) == d0(2026, 11, 30))
        #expect(MonthGrid.move(d0(2026, 12, 31), .right, calendar: cal) == d0(2027, 1, 1))
        #expect(MonthGrid.move(d0(2026, 12, 3), .up, calendar: cal) == d0(2026, 11, 26))
        #expect(MonthGrid.move(d0(2026, 12, 28), .down, calendar: cal) == d0(2027, 1, 4))
        // 시각이 섞인 커서도 결과는 그날 0시
        #expect(MonthGrid.move(day(2026, 12, 1, hour: 15), .right, calendar: cal) == d0(2026, 12, 2))
    }

    @Test func addMonths_wrapsYear() {
        #expect(MonthGrid.addMonths(1, to: d0(2026, 12, 1), calendar: cal) == d0(2027, 1, 1))
        #expect(MonthGrid.addMonths(-1, to: d0(2026, 1, 1), calendar: cal) == d0(2025, 12, 1))
        #expect(MonthGrid.addMonths(1, to: d0(2026, 1, 31), calendar: cal) == d0(2026, 2, 1))
    }

    @Test func cursorMovingMonths_sameDay() {
        #expect(MonthGrid.cursorMovingMonths(1, from: d0(2026, 12, 15), calendar: cal) == d0(2027, 1, 15))
        // 시각이 섞인 커서도 결과는 그날 0시
        #expect(MonthGrid.cursorMovingMonths(-1, from: day(2026, 12, 15, hour: 15), calendar: cal) == d0(2026, 11, 15))
    }

    @Test func cursorMovingMonths_missingDayGoesToLastDay() {
        #expect(MonthGrid.cursorMovingMonths(1, from: d0(2027, 1, 31), calendar: cal) == d0(2027, 2, 28))
        // 윤년
        #expect(MonthGrid.cursorMovingMonths(1, from: d0(2028, 1, 31), calendar: cal) == d0(2028, 2, 29))
        #expect(MonthGrid.cursorMovingMonths(-1, from: d0(2027, 3, 31), calendar: cal) == d0(2027, 2, 28))
        #expect(MonthGrid.cursorMovingMonths(1, from: d0(2026, 10, 31), calendar: cal) == d0(2026, 11, 30))
    }

    @Test func cursorMovingMonths_wrapsYear() {
        #expect(MonthGrid.cursorMovingMonths(-12, from: d0(2026, 12, 3), calendar: cal) == d0(2025, 12, 3))
        #expect(MonthGrid.cursorMovingMonths(1, from: d0(2026, 12, 31), calendar: cal) == d0(2027, 1, 31))
    }

    @Test func title_korean() {
        #expect(MonthGrid.title(month: d0(2026, 12, 1), calendar: cal) == "2026년 12월")
        #expect(MonthGrid.title(month: d0(2027, 1, 1), calendar: cal) == "2027년 1월")
    }

    @Test func startOfMonth_isFirstDayMidnight() {
        #expect(MonthGrid.startOfMonth(day(2026, 12, 15, hour: 23), calendar: cal) == d0(2026, 12, 1))
    }

    @Test func weekdayLabels_startSunday() {
        #expect(MonthGrid.weekdayLabels == ["일", "월", "화", "수", "목", "금", "토"])
    }
}
