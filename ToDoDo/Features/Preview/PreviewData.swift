import Foundation
import SwiftData

/// 프리뷰용 샘플 데이터 (E 시안과 같은 내용). 메모리 저장소라 디스크에 남지 않는다.
enum PreviewData {
    static func makeContainer() -> ModelContainer {
        // 프리뷰 전용이므로 실패하면 바로 멈춰도 된다(try!).
        let container = try! AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let calendar = Calendar.current
        let today = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: Date()) ?? Date()
        // 오늘로부터 n일 뒤
        func days(_ n: Int) -> Date { calendar.date(byAdding: .day, value: n, to: today) ?? today }

        func group(_ name: String, _ color: GroupColor, _ order: Int) -> TodoGroup {
            let g = TodoGroup()
            context.insert(g)
            g.name = name
            g.color = color
            g.order = order
            return g
        }
        let maintenance = group("고객사 유지보수", .blue, 0)
        let intern = group("인턴 교육", .orange, 1)
        let prototype = group("신규 프로토타입", .green, 2)

        func tag(_ name: String) -> TodoTag {
            let t = TodoTag()
            context.insert(t)
            t.name = name
            return t
        }
        let deploy = tag("배포")
        let urgent = tag("긴급")
        let education = tag("교육자료")
        let ui = tag("UI")

        // 할 일 하나를 만든다. subs: (제목, 완료 여부) 목록
        func item(_ title: String, group: TodoGroup, tags: [TodoTag], priority: Priority,
                  deadline: Date?, pinned: Bool = false, subs: [(String, Bool)] = [],
                  notes: String = "", createdOffset: Int) {
            let i = TodoItem()
            context.insert(i)
            i.title = title
            i.group = group
            i.tags = tags
            i.priority = priority
            i.whenDate = today
            i.deadline = deadline
            i.isPinned = pinned
            i.notes = notes
            i.createdAt = calendar.date(byAdding: .minute, value: createdOffset, to: days(-3)) ?? today
            // enumerated(): (순서, 값) 쌍으로 돌린다
            for (index, sub) in subs.enumerated() {
                let s = Subtask()
                context.insert(s)
                s.title = sub.0
                s.isDone = sub.1
                s.order = index
                s.item = i
            }
        }

        item("고객사A 운영 패치 배포", group: maintenance, tags: [deploy, urgent], priority: .high,
             deadline: days(2), pinned: true,
             subs: [("테스트 서버 반영", true), ("회귀 테스트", false),
                    ("고객사 담당자에게 일정 공유", false), ("운영 서버 반영", false)],
             notes: "운영 서버 반영 전 테스트 서버에서 회귀 테스트 필수.\n배포 가능 시간: 18시 이후.",
             createdOffset: 0)
        item("인턴 2주차 CAP 실습 자료 준비", group: intern, tags: [education], priority: .medium,
             deadline: days(5), pinned: true,
             subs: [("CDS 모델링 예제", true), ("서비스 핸들러 예제", true),
                    ("HANA Cloud 연결 가이드", false), ("실습 과제 문서", false), ("정답 코드 정리", false)],
             notes: "CAP 실습은 로컬 SQLite로 시작해서 3일차에 HANA Cloud로 전환.",
             createdOffset: 1)
        item("로그인 세션 만료 오류 원인 확인", group: maintenance, tags: [urgent], priority: .high,
             deadline: days(0), createdOffset: 2)
        item("프로토타입 대시보드 화면 설계", group: prototype, tags: [ui], priority: .none,
             deadline: days(9),
             subs: [("요구사항 정리", false), ("와이어프레임", false), ("고객사 리뷰", false)],
             createdOffset: 3)
        item("주간 유지보수 보고서 작성", group: maintenance, tags: [], priority: .none,
             deadline: nil, createdOffset: 4)

        try? context.save()
        return container
    }

    /// 시안처럼 첫 할 일("고객사A 운영 패치 배포")이 선택된 상태
    static func sampleState(in container: ModelContainer) -> AppState {
        let state = AppState()
        let descriptor = FetchDescriptor<TodoItem>(predicate: #Predicate { $0.title == "고객사A 운영 패치 배포" })
        state.selectedItemID = try? container.mainContext.fetch(descriptor).first?.persistentModelID
        return state
    }
}
