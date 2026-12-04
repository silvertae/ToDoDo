import Testing
import Foundation
import SwiftData
@testable import ToDoDo

@MainActor
struct ListRulesTests {
    private let today = day(2026, 12, 2)
    private var rules: ListRules { ListRules(today: today, calendar: testCalendar) }

    private func make(_ title: String, when: Date? = nil, deadline: Date? = nil,
                      pinned: Bool = false, priority: Priority = .none,
                      created: Date = day(2026, 11, 1), completed: Date? = nil) -> TodoItem {
        let item = TodoItem()
        item.title = title
        item.whenDate = when
        item.deadline = deadline
        item.isPinned = pinned
        item.priority = priority
        item.createdAt = created
        item.completedAt = completed
        return item
    }

    @Test func 오늘_When이나_지난_When은_오늘에_들어간다() {
        #expect(rules.isInToday(make("a", when: day(2026, 12, 2))))
        #expect(rules.isInToday(make("b", when: day(2026, 12, 1))))
        #expect(!rules.isInToday(make("c", when: day(2026, 12, 3))))
    }

    @Test func 오늘_마감이나_지난_마감은_오늘에_들어간다() {
        #expect(rules.isInToday(make("a", deadline: day(2026, 12, 2, hour: 23))))
        #expect(rules.isInToday(make("b", deadline: day(2026, 11, 30))))
    }

    @Test func When_오늘_마감_다음주는_오늘에만_나온다() {
        let item = make("a", when: day(2026, 12, 2), deadline: day(2026, 12, 9))
        #expect(rules.isInToday(item))
        #expect(!rules.isUpcoming(item))
    }

    @Test func 내일_이후_When이나_마감은_다가오는_일() {
        let item = make("a", when: day(2026, 12, 3))
        #expect(rules.isUpcoming(item))
        #expect(rules.upcomingDay(item) == testCalendar.startOfDay(for: day(2026, 12, 3)))
        #expect(rules.isUpcoming(make("b", deadline: day(2026, 12, 20))))
    }

    @Test func 다가오는_일_날짜는_더_이른_쪽() {
        let item = make("a", when: day(2026, 12, 9), deadline: day(2026, 12, 5))
        #expect(rules.upcomingDay(item) == testCalendar.startOfDay(for: day(2026, 12, 5)))
    }

    @Test func 날짜_없는_할일은_어느_자동목록에도_없다() {
        let item = make("a")
        #expect(!rules.isInToday(item))
        #expect(!rules.isUpcoming(item))
        let all = [item]
        #expect(rules.items(for: .today, from: all).isEmpty)
        #expect(rules.items(for: .upcoming, from: all).isEmpty)
        #expect(rules.items(for: .pinned, from: all).isEmpty)
    }

    @Test func 고정만으로는_오늘에_들어가지_않는다() {
        let item = make("a", pinned: true)
        let all = [item]
        #expect(rules.items(for: .today, from: all).isEmpty)
        #expect(rules.items(for: .pinned, from: all).count == 1)
    }

    @Test func 완료한_고정_할일은_Logbook에만_있다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let group = TodoGroup()
        context.insert(group)
        let item = make("a", when: day(2026, 12, 2), pinned: true, completed: day(2026, 12, 1))
        context.insert(item)
        item.group = group
        let all = [item]
        #expect(rules.items(for: .today, from: all).isEmpty)
        #expect(rules.items(for: .pinned, from: all).isEmpty)
        #expect(rules.items(in: group, from: all).isEmpty)
        #expect(rules.items(for: .logbook, from: all).count == 1)
        #expect(rules.count(for: .logbook, from: all) == 1)
        #expect(rules.count(for: .today, from: all) == 0)
    }

    @Test func 자정이_지나면_어제의_다가오는_일이_오늘이_된다() {
        let item = make("a", when: day(2026, 12, 3))
        #expect(ListRules(today: day(2026, 12, 2), calendar: testCalendar).isUpcoming(item))
        let next = ListRules(today: day(2026, 12, 3, hour: 0), calendar: testCalendar)
        #expect(next.isInToday(item))
        #expect(!next.isUpcoming(item))
    }

    @Test func 정렬_고정_마감_중요도_만든순() {
        let items = [
            make("만든늦음", priority: .high, created: day(2026, 11, 5)),
            make("중요낮음", priority: .low, created: day(2026, 11, 1)),
            make("중요높음", priority: .high, created: day(2026, 11, 2)),
            make("마감늦음", deadline: day(2026, 12, 9)),
            make("마감이름", deadline: day(2026, 12, 3)),
            make("고정", pinned: true, created: day(2026, 11, 20)),
            make("만든이름", priority: .high, created: day(2026, 11, 2, hour: 8)),
        ]
        let titles = TodoSort.sorted(items).map(\.title)
        #expect(titles == ["고정", "마감이름", "마감늦음", "만든이름", "중요높음", "만든늦음", "중요낮음"])
    }

    @Test func Logbook은_최근_완료순() {
        let a = make("a", completed: day(2026, 11, 20))
        let b = make("b", completed: day(2026, 12, 1))
        let c = make("c")
        #expect(rules.items(for: .logbook, from: [a, b, c]).map(\.title) == ["b", "a"])
    }

    @Test func 그룹_nil은_미분류만() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let group = TodoGroup()
        context.insert(group)
        let inGroup = make("g")
        let loose = make("l")
        context.insert(inGroup)
        context.insert(loose)
        inGroup.group = group
        let all = [inGroup, loose]
        #expect(rules.items(in: nil, from: all).map(\.title) == ["l"])
        #expect(rules.items(in: group, from: all).map(\.title) == ["g"])
    }

    @Test func 태그_목록은_미완료만() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let tag = TodoTag()
        context.insert(tag)
        let open = make("o")
        let done = make("d", completed: day(2026, 12, 1))
        context.insert(open)
        context.insert(done)
        open.tags = [tag]
        done.tags = [tag]
        #expect(rules.items(tagged: tag, from: [open, done]).map(\.title) == ["o"])
    }

    @Test func 다가오는_일_구역은_날짜별로_묶인다() {
        let all = [
            make("a", when: day(2026, 12, 5)),
            make("b", deadline: day(2026, 12, 9)),
            make("c", deadline: day(2026, 12, 5, hour: 20)),
        ]
        let sections = rules.upcomingSections(from: all)
        #expect(sections.count == 2)
        #expect(sections[0].items.count == 2)
        #expect(sections[0].day == testCalendar.startOfDay(for: day(2026, 12, 5)))
        #expect(sections[1].items.map(\.title) == ["b"])
    }

    @Test func 다가오는_일_개수는_미래_일정이_있는_할_일을_한_번씩_센다() {
        let future = day(2026, 12, 7)
        let alsoToday = make("오늘과 겹침", when: today, deadline: future)
        let twoFutureDates = make("미래 날짜 두 개", when: future, deadline: day(2026, 12, 9))
        let someday = make("언젠가는", deadline: future)
        ItemActions.setWhen(someday, date: nil, isSomeday: true)
        let staleSomeday = make("남아 있는 실행일", when: future)
        staleSomeday.isSomeday = true
        let completed = make("완료", when: future, completed: today)
        let deleted = make("휴지통", deadline: future)
        deleted.deletedAt = today
        let past = make("지난 일", when: day(2026, 12, 1))

        #expect(rules.count(for: .upcoming, from: [alsoToday, twoFutureDates, someday, staleSomeday,
                                                    completed, deleted, past]) == 3)
    }

    @Test func 개수_도우미는_items_개수와_같다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)  // 컨테이너를 변수로 붙들어 둔다
        let context = container.mainContext
        let group = TodoGroup()
        let tag = TodoTag()
        context.insert(group)
        context.insert(tag)
        let all = [
            make("a", when: day(2026, 12, 2), pinned: true),
            make("b", deadline: day(2026, 12, 1)),
            make("c", when: day(2026, 12, 5)),
            make("d", deadline: day(2026, 12, 9), pinned: true),
            make("e", completed: day(2026, 12, 1)),
            make("f", when: day(2026, 12, 2), completed: day(2026, 12, 2)),
            make("g"),
        ]
        all.forEach(context.insert)
        all[0].group = group
        all[2].group = group
        all[4].group = group
        all[1].tags = [tag]
        all[5].tags = [tag]

        for list in SmartList.allCases {
            #expect(rules.count(for: list, from: all) == rules.items(for: list, from: all).count)
        }
        #expect(rules.count(in: group, from: all) == rules.items(in: group, from: all).count)
        #expect(rules.count(in: nil, from: all) == rules.items(in: nil, from: all).count)
        #expect(rules.count(tagged: tag, from: all) == rules.items(tagged: tag, from: all).count)
        #expect(rules.count(in: group, from: all) == 2)
        #expect(rules.count(tagged: tag, from: all) == 1)
    }
}
