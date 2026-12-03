import Foundation
import SwiftData

/// Quick Entry 창에서 입력 중인 값 묶음. 저장 규칙만 담은 순수 로직이다.
/// Equatable: 값이 같은지 == 로 비교할 수 있게 해 준다 (JS의 깊은 비교와 비슷).
struct QuickEntryDraft: Equatable {
    var title = ""
    var notes = ""
    var whenDate: Date?
    var deadline: Date?
    var priority: Priority = .none
    var groupID: PersistentIdentifier?  // 그룹 객체 대신 ID만 들고 있다
    var tagText = ""  // 쉼표로 구분한 태그 입력 그대로

    /// 제목이 공백뿐이 아니면 저장할 수 있다.
    var canSave: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// 할 일을 만들어 저장하고 돌려준다. 제목이 비었으면 아무것도 하지 않고 nil.
    @discardableResult
    func save(groups: [TodoGroup], calendar: Calendar, in context: ModelContext) -> TodoItem? {
        guard canSave else { return nil }
        let item = TodoItem()
        context.insert(item)
        item.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        item.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        item.whenDate = whenDate.map { DayNormalizer.startOfDay($0, calendar: calendar) }
        item.deadline = deadline.map { DayNormalizer.startOfDay($0, calendar: calendar) }
        item.priority = priority
        // 그룹이 그 사이 지워졌으면 목록에 없으므로 미분류(nil)가 된다.
        item.group = groupID.flatMap { id in groups.first { $0.persistentModelID == id } }
        TagEditing.addTags(from: tagText, to: item, in: context)
        do {
            try context.save()
        } catch {
            assertionFailure("저장 실패: \(error)")
        }
        return item
    }
}
