import Foundation
import SwiftData

// #if DEBUG: 디버그 빌드에만 포함된다. 배포(릴리스) 앱에는 들어가지 않는다.
#if DEBUG
/// 성능 점검용 샘플 데이터. 난수 없이 번호(i)로 규칙을 정해 매번 같은 결과가 나온다.
enum SampleData {
    /// 저장소가 비어 있을 때만 그룹 5개, 태그 10개, 할 일 count개를 넣고 저장한다. 넣었으면 true.
    static func seedIfEmpty(count: Int, in context: ModelContext, now: Date, calendar: Calendar) throws -> Bool {
        guard try context.fetchCount(FetchDescriptor<TodoItem>()) == 0 else { return false }

        let today = DayNormalizer.startOfDay(now, calendar: calendar)
        // 오늘로부터 n일 뒤 0시
        func days(_ n: Int) -> Date {
            DayNormalizer.startOfDay(calendar.date(byAdding: .day, value: n, to: today) ?? today, calendar: calendar)
        }

        let colors = GroupColor.allCases
        var groups: [TodoGroup] = []
        for n in 0..<5 {
            let g = TodoGroup()
            context.insert(g)
            g.name = "샘플 그룹 \(n)"
            g.color = colors[n % colors.count]
            g.order = n
            groups.append(g)
        }
        var tags: [TodoTag] = []
        for n in 0..<10 {
            let t = TodoTag()
            context.insert(t)
            t.name = "샘플태그\(n)"
            tags.append(t)
        }

        // i % 7 에 따른 When 날짜(오늘 기준 일수). 6이면 없음.
        let whenOffsets: [Int?] = [-3, 0, 2, 7, 14, 30, nil]

        for i in 0..<count {
            let item = TodoItem()
            context.insert(item)
            item.title = "샘플 할 일 \(i)"
            if i % 3 == 0 { item.notes = "메모 \(i)" }
            if let offset = whenOffsets[i % 7] { item.whenDate = days(offset) }
            if i % 5 == 0 { item.deadline = days(i % 21) }   // 0~20일
            item.priority = Priority(rawValue: i % 4) ?? .none
            item.isPinned = i % 50 == 0
            if i % 4 == 0 { item.completedAt = today }
            item.createdAt = calendar.date(byAdding: .minute, value: i, to: days(-30)) ?? today
            // 그룹은 i % 6, 5는 미분류(nil)
            if i % 6 < 5 { item.group = groups[i % 6] }
            if i % 3 == 0 {
                var picked = [tags[i % 10]]
                if i % 2 == 0 { picked.append(tags[(i + 3) % 10]) }
                item.tags = picked
            }
            if i % 10 == 0 {
                for s in 0..<3 {
                    let sub = Subtask()
                    context.insert(sub)
                    sub.title = "하위 할 일 \(s)"
                    sub.isDone = s == 0
                    sub.order = s
                    sub.item = item
                }
            }
        }
        try context.save()
        return true
    }
}
#endif
