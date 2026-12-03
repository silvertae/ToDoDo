import Testing
import Foundation
import SwiftData
@testable import ToDoDo

/// 1,000개 기준 성능 가드. 기준(0.1초)은 일부러 넉넉하게 잡아 흔들리지 않게 했다.
@MainActor
struct PerformanceTests {
    private let now = day(2026, 12, 3)
    private let limit = Duration.milliseconds(100)

    // 1,000개를 시드하고 (컨테이너, 항목, 그룹, 태그)를 돌려준다. 컨테이너는 테스트가 끝날 때까지 들고 있어야 한다.
    private func seeded() throws -> (ModelContainer, [TodoItem], [TodoGroup], [TodoTag]) {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        _ = try SampleData.seedIfEmpty(count: 1000, in: context, now: now, calendar: testCalendar)
        return (container,
                try context.fetch(FetchDescriptor<TodoItem>()),
                try context.fetch(FetchDescriptor<TodoGroup>()),
                try context.fetch(FetchDescriptor<TodoTag>()))
    }

    @Test func 검색_빠름() throws {
        let (container, items, _, _) = try seeded()
        withExtendedLifetime(container) {
            let elapsed = ContinuousClock().measure {
                _ = SearchMatcher.items(matching: "샘플 1", in: items)
            }
            #expect(elapsed < limit)
        }
    }

    @Test func 오늘_다가오는일_빠름() throws {
        let (container, items, groups, tags) = try seeded()
        withExtendedLifetime(container) {
            let rules = ListRules(today: now, calendar: testCalendar)
            let dueText = DueText(today: now, calendar: testCalendar)
            for list in [SmartList.today, .upcoming] {
                let elapsed = ContinuousClock().measure {
                    _ = TaskListSections.make(selection: .smart(list), items: items, groups: groups,
                                              tags: tags, rules: rules, dueText: dueText)
                }
                #expect(elapsed < limit)
            }
        }
    }

    @Test func 알림계획_빠름() throws {
        let (container, items, _, _) = try seeded()
        withExtendedLifetime(container) {
            let elapsed = ContinuousClock().measure {
                _ = DeadlineReminders.plan(items: items, now: now, minutes: 540, calendar: testCalendar)
            }
            #expect(elapsed < limit)
        }
    }
}
