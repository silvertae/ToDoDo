import Foundation
import Testing
import SwiftData
@testable import ToDoDo

@MainActor
struct DeadlineRemindersTests {
    /// 테스트용 할 일 만들기 (컨테이너는 호출한 쪽이 붙잡고 있어야 한다)
    private func make(_ context: ModelContext, _ title: String, deadline: Date?,
                      priority: Priority = .none, done: Bool = false,
                      createdAt: Date = Date()) -> TodoItem {
        let item = TodoItem()
        item.title = title
        item.deadline = deadline
        item.priority = priority
        item.createdAt = createdAt
        if done { item.completedAt = day(2026, 12, 1) }
        context.insert(item)
        return item
    }

    private func plan(_ items: [TodoItem], now: Date = day(2026, 12, 3, hour: 10),
                      minutes: Int = 540) -> [DeadlineReminder] {
        DeadlineReminders.plan(items: items, now: now, minutes: minutes, calendar: testCalendar)
    }

    @Test func 완료와_마감없음은_제외() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let items = [
            make(context, "미완료", deadline: day(2026, 12, 4, hour: 0)),
            make(context, "완료", deadline: day(2026, 12, 4, hour: 0), done: true),
            make(context, "마감없음", deadline: nil),
        ]
        let result = plan(items)
        #expect(result.count == 1)
        #expect(result[0].body == "미완료")
    }

    @Test func 같은날은_하나로_묶음() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let d = day(2026, 12, 4, hour: 0)
        let items = [
            make(context, "A", deadline: d, priority: .medium),
            make(context, "B", deadline: d, priority: .high),
        ]
        let result = plan(items)
        #expect(result.count == 1)
        #expect(result[0].body == "B, A")
    }

    @Test func 세개부터_외_N개() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let d = day(2026, 12, 4, hour: 0)
        let base = day(2026, 12, 1)
        let names = ["A", "B", "C", "D", "E"]
        let items = names.enumerated().map { i, n in
            make(context, n, deadline: d, createdAt: base.addingTimeInterval(Double(i)))
        }
        #expect(plan(Array(items.prefix(3)))[0].body == "A, B 외 1개")
        #expect(plan(items)[0].body == "A, B 외 3개")
    }

    @Test func 시각과_식별자() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let items = [make(context, "A", deadline: day(2026, 12, 4, hour: 0))]
        let r = plan(items)[0]
        #expect(r.fireDate == day(2026, 12, 4, hour: 9))
        #expect(r.id == "deadline-2026-12-04")
        #expect(r.title == "오늘 마감")
    }

    @Test func 설정시각_반영() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let items = [make(context, "A", deadline: day(2026, 12, 4, hour: 0))]
        let r = plan(items, minutes: 1050)[0]
        #expect(r.fireDate == testCalendar.date(from: DateComponents(year: 2026, month: 12, day: 4, hour: 17, minute: 30)))
    }

    @Test func 오늘_마감_경계() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let today = [make(context, "A", deadline: day(2026, 12, 3, hour: 0))]
        #expect(plan(today, now: day(2026, 12, 3, hour: 8).addingTimeInterval(59 * 60)).count == 1)
        #expect(plan(today, now: day(2026, 12, 3, hour: 9)).count == 0)
        let past = [make(context, "B", deadline: day(2026, 12, 2, hour: 0))]
        #expect(plan(past, now: day(2026, 12, 3, hour: 8)).count == 0)
    }

    @Test func 가까운_60개만() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let start = day(2026, 12, 4, hour: 0)
        let items = (0..<61).map { i in
            make(context, "t\(i)", deadline: testCalendar.date(byAdding: .day, value: i, to: start))
        }
        let result = plan(items.reversed())
        #expect(result.count == 60)
        #expect(result[0].id == "deadline-2026-12-04")
        #expect(result.map(\.fireDate) == result.map(\.fireDate).sorted())
        let lastDay = testCalendar.date(byAdding: .day, value: 60, to: start)!
        let lastFire = testCalendar.date(byAdding: .minute, value: 540, to: lastDay)!
        #expect(!result.contains { $0.fireDate == lastFire })
    }

    @Test func 제목없음_표시() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let items = [make(context, "  ", deadline: day(2026, 12, 4, hour: 0))]
        #expect(plan(items)[0].body == "제목 없음")
    }

    @Test func 분_변환() {
        let t = testCalendar.date(from: DateComponents(year: 2026, month: 12, day: 3, hour: 17, minute: 30))!
        #expect(DeadlineReminders.minutes(from: t, calendar: testCalendar) == 1050)
        let d = DeadlineReminders.date(fromMinutes: 540, on: day(2026, 12, 3, hour: 15), calendar: testCalendar)
        #expect(d == day(2026, 12, 3, hour: 9))
    }
}
