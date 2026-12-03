import Foundation
import SwiftData

enum TagEditing {
    /// 앞뒤 공백과 앞쪽 `#`을 모두 걷어 낸 이름. 비면 nil.
    static func normalizedName(_ raw: String) -> String? {
        var name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        // "# #배포"처럼 # 사이에 공백이 끼어도 되도록, 더 줄지 않을 때까지 되풀이한다.
        var previous: String
        repeat {
            previous = name
            while name.hasPrefix("#") { name.removeFirst() }
            name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        } while name != previous
        return name.isEmpty ? nil : name
    }

    /// 이름이 같은(대소문자 무시) 기존 태그를 재사용하고, 없으면 새로 만든다.
    @discardableResult
    static func addTag(named raw: String, to item: TodoItem, existing: [TodoTag], in context: ModelContext) -> TodoTag? {
        guard let name = normalizedName(raw) else { return nil }
        let tag: TodoTag
        if let found = existing.first(where: { $0.name.localizedCaseInsensitiveCompare(name) == .orderedSame }) {
            tag = found
        } else {
            tag = TodoTag()
            tag.name = name
            context.insert(tag)
        }
        var tags = item.tags ?? []
        if !tags.contains(where: { $0 === tag }) {
            tags.append(tag)
            item.tags = tags
        }
        return tag
    }

    /// 태그를 떼고, 더 이상 쓰는 할 일이 없으면 태그 자체를 지운다.
    static func removeTag(_ tag: TodoTag, from item: TodoItem, in context: ModelContext) {
        item.tags = (item.tags ?? []).filter { $0 !== tag }
        // 역관계 배열이 아직 갱신 전일 수 있어, 이 할 일을 제외하고 센다.
        let stillUsed = (tag.items ?? []).contains { $0 !== item }
        if !stillUsed {
            context.delete(tag)
        }
    }

    /// 쉼표로 나눈 이름마다 태그를 붙인다. 빈 조각은 건너뛴다.
    /// 기존 태그 목록은 저장소에서 바로 읽고, 이번에 만든 태그도 목록에 더해서
    /// 같은 새 이름이 두 번 나와도 태그가 둘 생기지 않게 한다.
    /// 기존 태그 조회가 실패하면 오류를 던진다 — 빈 목록으로 보고 진행하면 같은 이름 태그가 하나 더 생기므로.
    /// 이번에 새로 만든 태그만 돌려준다(Quick Entry가 저장 실패 때 되돌리는 데 쓴다).
    /// fetchTags: 조회 동작. 테스트에서 실패를 흉내 내려고 바꿔 끼운다(기본값은 실제 조회).
    @discardableResult
    static func addTags(
        from input: String, to item: TodoItem, in context: ModelContext,
        fetchTags: (ModelContext) throws -> [TodoTag] = { try $0.fetch(FetchDescriptor<TodoTag>()) }
    ) throws -> [TodoTag] {
        // try: 실패하면 여기서 바로 오류를 호출한 쪽으로 던지고 끝난다
        var existing = try fetchTags(context)
        var created: [TodoTag] = []
        for part in input.split(separator: ",") {
            guard let tag = TagEditing.addTag(named: String(part), to: item, existing: existing, in: context)
            else { continue }
            // ===: 같은 객체인지 비교 (값이 아니라 참조 비교)
            if !existing.contains(where: { $0 === tag }) {
                existing.append(tag)
                created.append(tag)
            }
        }
        return created
    }
}
