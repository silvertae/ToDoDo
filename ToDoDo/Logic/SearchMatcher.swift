import Foundation
import SwiftData

/// ⌘K 검색의 매칭·순위·이동 목적지 규칙. (화면 코드 없이 순수 로직만)
enum SearchMatcher {
    /// 공백·줄바꿈으로 나누고 앞쪽 `#`을 걷는다. 빈 조각은 버린다.
    static func tokens(_ query: String) -> [String] {
        query.components(separatedBy: .whitespacesAndNewlines)
            .compactMap { TagEditing.normalizedName($0) }
    }

    /// 모든 토큰이 제목·메모·하위 할 일 제목·태그 이름 중 어딘가에 있으면 true.
    static func matches(_ item: TodoItem, tokens: [String]) -> Bool {
        guard item.deletedAt == nil, !tokens.isEmpty else { return false }
        let fields = [item.title, item.notes]
            + (item.subtasks ?? []).map(\.title)
            + (item.tags ?? []).map(\.name)
        // localizedStandardContains: 대소문자·전각/반각을 무시하는 검색용 비교
        return tokens.allSatisfy { token in
            fields.contains { $0.localizedStandardContains(token) }
        }
    }

    /// 맞는 할 일을 순위대로 최대 limit개.
    /// 순위: 제목에 모두 있는 것 먼저 → 미완료 먼저 → 미완료는 만든 날 최신순, 완료는 완료한 날 최신순.
    static func items(matching query: String, in items: [TodoItem], limit: Int = 50) -> [TodoItem] {
        let tokens = tokens(query)
        let found = items.filter { matches($0, tokens: tokens) }

        func recency(_ item: TodoItem) -> Date {
            item.completedAt ?? item.createdAt
        }

        // 제목 일치 여부는 항목마다 한 번만 계산해 둔다(정렬 비교마다 다시 계산하면 느리다).
        let ranked = found.enumerated().map { offset, item in
            (offset: offset, item: item, inTitle: tokens.allSatisfy { item.title.localizedStandardContains($0) })
        }
        let sorted = ranked.sorted { a, b in
            if a.inTitle != b.inTitle { return a.inTitle }
            if a.item.isCompleted != b.item.isCompleted { return !a.item.isCompleted }
            if recency(a.item) != recency(b.item) { return recency(a.item) > recency(b.item) }
            return a.offset < b.offset // 같으면 받은 순서 유지
        }
        return Array(sorted.prefix(limit).map(\.item))
    }

    /// 이동할 곳 후보. 입력이 비면 자동 목록 + 그룹 전체, 아니면 이름에 입력이 든 것만.
    static func destinations(matching query: String, groups: [TodoGroup], tags: [TodoTag],
                             hasUnclassified: Bool, projects: [TodoProject] = []) -> [SidebarSelection] {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty {
            return SmartList.allCases.map { .smart($0) }
                + groups.map { .group($0.persistentModelID) }
                + projects.map { .project($0.persistentModelID) }
        }
        let tagText = TagEditing.normalizedName(text) ?? text

        var result: [SidebarSelection] = []
        result += SmartList.allCases.filter { $0.title.localizedStandardContains(text) }.map { .smart($0) }
        result += groups.filter { $0.name.localizedStandardContains(text) }.map { .group($0.persistentModelID) }
        result += projects.filter { $0.name.localizedStandardContains(text) }.map { .project($0.persistentModelID) }
        if hasUnclassified && "미분류".localizedStandardContains(text) {
            result.append(.unclassified)
        }
        result += tags.filter { $0.name.localizedStandardContains(tagText) }.map { .tag($0.persistentModelID) }
        return result
    }

    /// 검색 결과를 눌렀을 때 열 사이드바 목적지.
    static func destination(for item: TodoItem) -> SidebarSelection {
        if item.isCompleted { return .smart(.logbook) }
        if let project = item.project { return .project(project.persistentModelID) }
        if let group = item.group { return .group(group.persistentModelID) }
        return .unclassified
    }
}
