import Foundation
import SwiftData
import Testing
@testable import ToDoDo

@MainActor
struct UpcomingAgendaTests {
    private let today = day(2026, 12, 2)

    @Test func 예정일과_마감일을_각각_표시하고_같은_날은_합친다() {
        let separate = item(when: today, deadline: day(2026, 12, 5))
        let same = item(when: day(2026, 12, 4), deadline: day(2026, 12, 4, hour: 18))
        let both = item(when: day(2026, 12, 4), deadline: day(2026, 12, 6))
        let agenda = UpcomingAgenda(items: [separate, both, same], today: today, calendar: testCalendar)

        let fourth = testCalendar.startOfDay(for: day(2026, 12, 4))
        let fifth = testCalendar.startOfDay(for: day(2026, 12, 5))
        let sixth = testCalendar.startOfDay(for: day(2026, 12, 6))
        #expect(agenda.days.map(\.date) == [fourth, fifth, sixth])
        #expect(agenda.day(on: day(2026, 12, 4))?.entries.map(\.isDeadline) == [true, false])
        #expect(agenda.day(on: fourth)?.entries.map(\.isScheduled) == [true, true])
        #expect(agenda.day(on: fifth)?.entries.map(\.isScheduled) == [false])
        #expect(agenda.day(on: fifth)?.entries.map(\.isDeadline) == [true])
        #expect(agenda.day(on: sixth)?.items == [both])
        #expect(agenda.countsByDay == [fourth: 2, fifth: 1, sixth: 1])
    }

    @Test func 완료나_삭제한_일과_오늘까지의_날짜는_표시하지_않는다() {
        let old = item(when: day(2026, 12, 1), deadline: today)
        let completed = item(when: day(2026, 12, 3))
        completed.completedAt = today
        let deleted = item(deadline: day(2026, 12, 4))
        deleted.deletedAt = today
        let agenda = UpcomingAgenda(items: [old, completed, deleted, TodoItem()], today: today, calendar: testCalendar)

        #expect(agenda.days.isEmpty)
        #expect(agenda.countsByDay.isEmpty)
        #expect(agenda.day(on: today) == nil)
    }

    @Test func 내일부터_7일은_날짜별로_이후는_연도와_월로_묶는다() {
        let near = item(when: day(2026, 12, 9))
        let later = item(when: day(2026, 12, 10), deadline: day(2026, 12, 12))
        let nextYear = item(when: day(2027, 1, 2), deadline: day(2027, 12, 2))
        let agenda = UpcomingAgenda(items: [nextYear, near, later], today: today, calendar: testCalendar)

        #expect(agenda.nearDays.flatMap(\.items) == [near])
        #expect(agenda.futureMonths.map(\.date) == [day(2026, 12, 1, hour: 0), day(2027, 1, 1, hour: 0), day(2027, 12, 1, hour: 0)])
        #expect(agenda.futureMonths.first?.days.map(\.date) == [day(2026, 12, 10, hour: 0), day(2026, 12, 12, hour: 0)])
    }

    @Test func 날짜_안에서_기존_목록_순서와_안정적인_동점_순서를_사용한다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let date = day(2026, 12, 4, hour: 0)
        let a = item(when: date)
        let b = item(when: date)
        let ordered = item(when: date)
        let pinned = item(when: date)
        pinned.isPinned = true
        for task in [a, b, ordered, pinned] {
            task.createdAt = today
            context.insert(task)
        }
        try TaskListOrder.upcoming(date, pinned: false).setRank(0, on: ordered)
        try context.save()

        let input = [a, b, ordered, pinned]
        let forward = UpcomingAgenda(items: input, today: today, calendar: testCalendar)
        let reversed = UpcomingAgenda(items: input.reversed(), today: today, calendar: testCalendar)
        let tied = [a, b].sorted { $0.persistentModelID < $1.persistentModelID }
        #expect(forward.days.first?.items == [pinned, ordered] + tied)
        #expect(forward.days.first?.items == reversed.days.first?.items)
    }

    @Test func 서머타임이_바뀌어도_일곱째_날까지_가까운_일정이다() {
        let today = nyCalendar.date(from: DateComponents(year: 2026, month: 3, day: 2, hour: 18))!
        let seventh = nyCalendar.date(from: DateComponents(year: 2026, month: 3, day: 9, hour: 23))!
        let eighth = nyCalendar.date(from: DateComponents(year: 2026, month: 3, day: 10, hour: 8))!
        let near = item(when: seventh)
        let later = item(when: eighth)
        let agenda = UpcomingAgenda(items: [later, near], today: today, calendar: nyCalendar)

        #expect(agenda.nearDays.flatMap(\.items) == [near])
        #expect(agenda.futureMonths.flatMap(\.days).flatMap(\.items) == [later])
    }

    private func item(when: Date? = nil, deadline: Date? = nil) -> TodoItem {
        let result = TodoItem()
        result.whenDate = when
        result.deadline = deadline
        return result
    }
}
