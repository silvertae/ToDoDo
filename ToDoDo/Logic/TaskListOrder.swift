import Foundation
import SwiftData

/// 같은 할 일이 여러 목록에 보여도 목록별 수동 순서는 독립적으로 저장한다.
enum TaskListOrder: Equatable {
    case group
    case today(pinned: Bool)
    case upcoming(Date, pinned: Bool)
    case someday(pinned: Bool)
    case pinned
    case tag(PersistentIdentifier, pinned: Bool)
    case project(PersistentIdentifier, pinned: Bool)

    private var key: String? {
        switch self {
        case .group: return nil
        case .today(let pinned): return "today/\(pinned)"
        case .upcoming(let day, let pinned): return "upcoming/\(day.timeIntervalSince1970)/\(pinned)"
        case .someday(let pinned): return "someday/\(pinned)"
        case .pinned: return "pinned"
        case .tag(let id, let pinned):
            return Self.key(for: id, prefix: "tag", pinned: pinned)
        case .project(let id, let pinned):
            return Self.key(for: id, prefix: "project", pinned: pinned)
        }
    }

    private static func key(for id: PersistentIdentifier, prefix: String, pinned: Bool) -> String? {
        guard let data = try? JSONEncoder.sortedKeysEncoder.encode(id) else { return nil }
        return "\(prefix)/\(data.base64EncodedString())/\(pinned)"
    }

    func rank(_ item: TodoItem) -> Int? {
        if self == .group { return item.manualOrder }
        guard let key else { return nil }
        return Self.ranks(item)[key]
    }

    func setRank(_ rank: Int, on item: TodoItem) throws {
        if self == .group {
            item.manualOrder = rank
        } else if let key {
            var ranks = Self.ranks(item)
            ranks[key] = rank
            item.listOrders = try JSONEncoder().encode(ranks)
        }
    }

    private static func ranks(_ item: TodoItem) -> [String: Int] {
        guard let data = item.listOrders else { return [:] }
        return (try? JSONDecoder().decode([String: Int].self, from: data)) ?? [:]
    }
}

private extension JSONEncoder {
    static var sortedKeysEncoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return encoder
    }
}
