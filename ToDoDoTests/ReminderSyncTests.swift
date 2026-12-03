import Foundation
import Testing
@testable import ToDoDo

@MainActor
struct ReminderSyncTests {
    /// 계획에 들어갈 알림 하나 (서울 시간)
    private func planned(_ m: Int, _ d: Int, hour: Int = 9, minute: Int = 0,
                         body: String = "A") -> DeadlineReminder {
        let fire = testCalendar.date(from: DateComponents(year: 2026, month: m, day: d,
                                                          hour: hour, minute: minute))!
        return DeadlineReminder(id: String(format: "deadline-2026-%02d-%02d", m, d),
                                fireDate: fire, title: "오늘 마감", body: body)
    }

    /// 이미 예약된 알림 하나 (시스템에서 읽어 온 모양)
    private func scheduled(_ m: Int, _ d: Int, hour: Int = 9, minute: Int = 0,
                           body: String = "A", id: String? = nil) -> ScheduledReminder {
        ScheduledReminder(
            id: id ?? String(format: "deadline-2026-%02d-%02d", m, d),
            title: "오늘 마감", body: body,
            fire: DateComponents(year: 2026, month: m, day: d, hour: hour, minute: minute)
        )
    }

    private func diff(_ p: [DeadlineReminder], _ s: [ScheduledReminder]) -> (remove: [String], add: [DeadlineReminder]) {
        ReminderSync.diff(planned: p, scheduled: s, calendar: testCalendar)
    }

    @Test func 같으면_아무것도_안함() {
        let r = diff([planned(12, 4), planned(12, 5, body: "B")],
                     [scheduled(12, 4), scheduled(12, 5, body: "B")])
        #expect(r.remove.isEmpty)
        #expect(r.add.isEmpty)
    }

    @Test func 없어진_날은_지운다() {
        let r = diff([planned(12, 5)], [scheduled(12, 4), scheduled(12, 5)])
        #expect(r.remove == ["deadline-2026-12-04"])
        #expect(r.add.isEmpty)
    }

    @Test func 새_날은_더한다() {
        let r = diff([planned(12, 4), planned(12, 5)], [scheduled(12, 4)])
        #expect(r.remove.isEmpty)
        #expect(r.add.map(\.id) == ["deadline-2026-12-05"])
    }

    @Test func 본문이나_시각이_바뀌면_다시_더한다() {
        // 같은 id로 add하면 시스템이 바꿔 끼우므로 지울 필요가 없다.
        let body = diff([planned(12, 4, body: "A, B")], [scheduled(12, 4, body: "A")])
        #expect(body.remove.isEmpty)
        #expect(body.add.map(\.id) == ["deadline-2026-12-04"])

        let time = diff([planned(12, 4, hour: 17, minute: 30)], [scheduled(12, 4)])
        #expect(time.remove.isEmpty)
        #expect(time.add.map(\.id) == ["deadline-2026-12-04"])
    }

    @Test func 우리_알림이_아니면_건드리지_않는다() {
        let other = scheduled(12, 4, id: "other-1")
        let r = diff([], [other])
        #expect(r.remove.isEmpty)
        #expect(r.add.isEmpty)
    }

    @Test func 시각_성분_외의_값은_비교하지_않는다() {
        // 시스템이 돌려준 성분에 달력·시간대 같은 값이 붙어 있어도 같은 알림으로 본다.
        var fire = DateComponents(year: 2026, month: 12, day: 4, hour: 9, minute: 0)
        fire.calendar = testCalendar
        fire.timeZone = testCalendar.timeZone
        let s = ScheduledReminder(id: "deadline-2026-12-04", title: "오늘 마감", body: "A", fire: fire)
        let r = diff([planned(12, 4)], [s])
        #expect(r.remove.isEmpty)
        #expect(r.add.isEmpty)
    }

    @Test func 시각을_모르면_다시_더한다() {
        // 달력 트리거가 아닌 예약 등 시각을 읽지 못한 경우
        let s = ScheduledReminder(id: "deadline-2026-12-04", title: "오늘 마감", body: "A",
                                  fire: DateComponents())
        let r = diff([planned(12, 4)], [s])
        #expect(r.add.map(\.id) == ["deadline-2026-12-04"])
    }
}
