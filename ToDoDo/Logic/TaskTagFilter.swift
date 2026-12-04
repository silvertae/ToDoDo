import Foundation
import SwiftData

enum TaskTagFilter {
    /// 선택한 태그가 목록에서 사라져도 필터를 닫을 수 있도록 이름과 ID를 보관한다.
    struct Option: Identifiable, Equatable {
        let id: PersistentIdentifier
        let name: String

        init(_ tag: TodoTag) {
            id = tag.persistentModelID
            name = tag.name
        }
    }

    static func tags(in items: [TodoItem], including selected: Option? = nil) -> [Option] {
        var byID: [PersistentIdentifier: Option] = [:]
        if let selected { byID[selected.id] = selected }
        for item in items {
            for tag in item.tags ?? [] {
                let option = Option(tag)
                byID[option.id] = option
            }
        }
        return byID.values.sorted { first, second in
            let comparison = first.name.localizedStandardCompare(second.name)
            return comparison == .orderedSame ? first.id < second.id : comparison == .orderedAscending
        }
    }

    static func items(_ items: [TodoItem], matching tagID: PersistentIdentifier?) -> [TodoItem] {
        guard let tagID else { return items }
        return items.filter { item in
            (item.tags ?? []).contains { $0.persistentModelID == tagID }
        }
    }
}
