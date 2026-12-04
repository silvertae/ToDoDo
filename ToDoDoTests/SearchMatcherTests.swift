import Testing
import Foundation
import SwiftData
@testable import ToDoDo

@MainActor
struct SearchMatcherTests {
    private func make(_ title: String, notes: String = "", created: Date = day(2026, 12, 1),
                      completed: Date? = nil) -> TodoItem {
        let item = TodoItem()
        item.title = title
        item.notes = notes
        item.createdAt = created
        item.completedAt = completed
        return item
    }

    @Test func 토큰은_공백으로_나누고_샵을_걷는다() {
        #expect(SearchMatcher.tokens("  #배포  고객사A ") == ["배포", "고객사A"])
        #expect(SearchMatcher.tokens("   ") == [])
    }

    @Test func 대소문자_무시() {
        #expect(SearchMatcher.matches(make("Deploy patch"), tokens: ["deploy"]))
    }

    @Test func 여러_단어는_모두_맞아야_하고_칸이_달라도_된다() {
        let item = make("운영 패치", notes: "고객사A 서버")
        #expect(SearchMatcher.matches(item, tokens: SearchMatcher.tokens("패치 고객사A")))
        #expect(!SearchMatcher.matches(item, tokens: SearchMatcher.tokens("패치 고객사B")))
    }

    @Test func 하위할일과_태그도_찾는다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let item = make("작업")
        context.insert(item)
        let sub = Subtask()
        sub.title = "로그 확인"
        sub.item = item
        context.insert(sub)
        let tag = TodoTag()
        tag.name = "배포"
        context.insert(tag)
        item.tags = [tag]
        try context.save()
        #expect(SearchMatcher.matches(item, tokens: SearchMatcher.tokens("로그")))
        #expect(SearchMatcher.matches(item, tokens: SearchMatcher.tokens("#배포")))
    }

    @Test func 완료한_할일도_결과에_있다() {
        let done = make("패치", completed: day(2026, 12, 2))
        #expect(SearchMatcher.items(matching: "패치", in: [done]).count == 1)
    }

    @Test func 순위는_제목맞음_미완료_최신순() {
        let a = make("패치 a", created: day(2026, 12, 1))
        let b = make("b", notes: "패치", created: day(2026, 12, 2))
        let c = make("패치 c", completed: day(2026, 12, 2))
        let d = make("패치 d", created: day(2026, 12, 2))
        let result = SearchMatcher.items(matching: "패치", in: [a, b, c, d])
        #expect(result.map(\.title) == [d, a, c, b].map(\.title))
    }

    @Test func 결과는_limit까지() {
        let all = (0..<60).map { make("패치 \($0)") }
        #expect(SearchMatcher.items(matching: "패치", in: all, limit: 50).count == 50)
    }

    @Test func 빈_입력은_결과_없음() {
        #expect(SearchMatcher.items(matching: " ", in: [make("패치")]).isEmpty)
    }

    private func groupsAndTags(_ context: ModelContext, groups: [String], tags: [String]) throws -> ([TodoGroup], [TodoTag]) {
        let gs = groups.map { name -> TodoGroup in
            let g = TodoGroup(); g.name = name; context.insert(g); return g
        }
        let ts = tags.map { name -> TodoTag in
            let t = TodoTag(); t.name = name; context.insert(t); return t
        }
        try context.save()
        return (gs, ts)
    }

    @Test func 빈_입력의_목적지는_자동목록과_그룹() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let (gs, ts) = try groupsAndTags(container.mainContext, groups: ["하나", "둘"], tags: ["태그"])
        let result = SearchMatcher.destinations(matching: "", groups: gs, tags: ts, hasUnclassified: true)
        #expect(result == [.smart(.today), .smart(.upcoming), .smart(.someday), .smart(.pinned),
                           .smart(.logbook), .smart(.trash),
                           .group(gs[0].persistentModelID), .group(gs[1].persistentModelID)])
    }

    @Test func 목적지는_이름으로_거른다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let (gs, ts) = try groupsAndTags(container.mainContext, groups: ["고객사A 유지보수"], tags: ["고객"])
        #expect(SearchMatcher.destinations(matching: "고객", groups: gs, tags: ts, hasUnclassified: true)
                == [.group(gs[0].persistentModelID), .tag(ts[0].persistentModelID)])
        #expect(SearchMatcher.destinations(matching: "미분", groups: gs, tags: ts, hasUnclassified: false) == [])
        #expect(SearchMatcher.destinations(matching: "미분", groups: gs, tags: ts, hasUnclassified: true) == [.unclassified])
        #expect(SearchMatcher.destinations(matching: "#고객", groups: gs, tags: ts, hasUnclassified: true)
                == [.tag(ts[0].persistentModelID)])
    }

    @Test func 결과를_열_목적지() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let (gs, _) = try groupsAndTags(context, groups: ["g"], tags: [])
        let done = make("완료", completed: day(2026, 12, 2))
        let grouped = make("그룹")
        grouped.group = gs[0]
        let loose = make("미분류")
        [done, grouped, loose].forEach { context.insert($0) }
        try context.save()
        #expect(SearchMatcher.destination(for: done) == .smart(.logbook))
        #expect(SearchMatcher.destination(for: grouped) == .group(gs[0].persistentModelID))
        #expect(SearchMatcher.destination(for: loose) == .unclassified)
    }
}
