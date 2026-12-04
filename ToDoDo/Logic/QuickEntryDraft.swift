import Foundation
import SwiftData

/// Quick Entry 창에서 입력 중인 값 묶음. 저장 규칙만 담은 순수 로직이다.
/// Equatable: 값이 같은지 == 로 비교할 수 있게 해 준다 (JS의 깊은 비교와 비슷).
struct QuickEntryDraft: Equatable {
    var title = ""
    var notes = ""
    var whenDate: Date?
    var isSomeday = false
    var deadline: Date?
    var groupID: PersistentIdentifier?  // 그룹 객체 대신 ID만 들고 있다
    var projectID: PersistentIdentifier?
    var tagText = ""  // 쉼표로 구분한 태그 입력 그대로

    /// 제목이 공백뿐이 아니면 저장할 수 있다.
    var canSave: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// 할 일을 만들어 저장하고 돌려준다. 제목이 비었으면 아무것도 하지 않고 nil.
    /// 태그 조회나 저장이 실패하면 이번에 넣은 할 일과 새 태그를 컨텍스트에서 뺀 뒤 오류를 던진다.
    /// (그래야 다시 ↩를 눌렀을 때 할 일이 두 개 생기지 않는다)
    /// throws: 이 함수는 오류를 던질 수 있다는 표시. 부르는 쪽은 try를 붙여야 한다.
    @discardableResult
    func save(groups: [TodoGroup], projects: [TodoProject] = [], calendar: Calendar, in context: ModelContext,
              commit: Persistence.Commit = Persistence.commit) throws -> TodoItem? {
        guard canSave else { return nil }
        let item = TodoItem()
        context.insert(item)
        item.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        item.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        ItemActions.setWhen(item, date: whenDate.map { DayNormalizer.startOfDay($0, calendar: calendar) },
                            isSomeday: isSomeday)
        item.deadline = deadline.map { DayNormalizer.startOfDay($0, calendar: calendar) }
        // 그룹이 그 사이 지워졌으면 목록에 없으므로 미분류(nil)가 된다.
        if let projectID, let project = projects.first(where: { $0.persistentModelID == projectID }) {
            ItemActions.moveToProject(item, to: project)
        } else {
            item.group = groupID.flatMap { id in groups.first { $0.persistentModelID == id } }
        }
        var createdTags: [TodoTag] = []
        do {
            createdTags = try TagEditing.addTags(from: tagText, to: item, in: context)
            try commit(context)
        } catch {
            // context.rollback()은 쓰지 않는다: 메인 창과 같은 mainContext라 메인 창의 저장 전 편집까지 지운다.
            // 이번에 넣은 것만 뺀다.
            context.delete(item)
            for tag in createdTags { context.delete(tag) }
            throw error  // 받은 오류를 그대로 다시 던진다
        }
        return item
    }
}
