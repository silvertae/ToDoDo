import Foundation
import SwiftData
import Observation

/// 사이드바에서 고른 항목. 그룹·태그는 모델 자체 대신 고유 식별자(PersistentIdentifier)를 담는다.
/// Hashable: 값 비교·선택 상태 비교에 쓸 수 있게 한다.
enum SidebarSelection: Hashable {
    case smart(SmartList)
    case group(PersistentIdentifier)
    case unclassified
    case tag(PersistentIdentifier)
}

/// 화면 전체가 공유하는 상태. @Observable: 값이 바뀌면 이 값을 읽는 뷰만 다시 그려진다.
@Observable
final class AppState {
    var sidebar: SidebarSelection = .smart(.today)
    var selectedItemID: PersistentIdentifier?
    var today: Date
    /// 테스트에서는 서울 시간대 달력을 넣는다.
    var calendar: Calendar = .current

    init(today: Date = Date()) {
        self.today = today
    }

    /// 날이 바뀌었을 때만 today를 바꾼다 (같은 날이면 그대로 → 불필요한 다시 그리기 없음).
    func refreshToday(now: Date = Date()) {
        if !calendar.isDate(now, inSameDayAs: today) {
            today = now
        }
    }

    var rules: ListRules { ListRules(today: today, calendar: calendar) }
    var dueText: DueText { DueText(today: today, calendar: calendar) }

    /// 선택한 그룹·태그가 사라졌으면 오늘로 돌아간다.
    func validateSidebar(groups: [TodoGroup], tags: [TodoTag]) {
        switch sidebar {
        case .group(let id):
            if !groups.contains(where: { $0.persistentModelID == id }) { sidebar = .smart(.today) }
        case .tag(let id):
            if !tags.contains(where: { $0.persistentModelID == id }) { sidebar = .smart(.today) }
        case .smart, .unclassified:
            break
        }
    }

    /// 그룹을 지운다. 보고 있던 그룹이면 먼저 오늘로 옮긴 뒤 지우고 저장한다.
    func deleteGroup(_ group: TodoGroup, in context: ModelContext) {
        if sidebar == .group(group.persistentModelID) {
            sidebar = .smart(.today)
        }
        GroupEditing.delete(group, in: context)
        do {
            try context.save()
        } catch {
            assertionFailure("저장 실패: \(error)")
        }
    }

    /// 지금 사이드바 선택에 맞는 기본값으로 새 할 일을 만들고 선택한다.
    /// groups/tags: 선택된 식별자를 실제 모델로 찾기 위한 목록.
    @discardableResult
    func makeNewItem(in context: ModelContext, groups: [TodoGroup], tags: [TodoTag]) -> TodoItem {
        let item = TodoItem()
        context.insert(item)
        switch sidebar {
        case .smart(.today):
            item.whenDate = QuickDate.today.date(today: today, calendar: calendar)  // 시각 없이 날짜만
        case .smart(.pinned):
            item.isPinned = true
        case .group(let id):
            item.group = groups.first { $0.persistentModelID == id }
        case .tag(let id):
            if let tag = tags.first(where: { $0.persistentModelID == id }) {
                item.tags = [tag]
            }
        case .smart(.upcoming):
            item.whenDate = QuickDate.tomorrow.date(today: today, calendar: calendar)
        case .smart(.logbook):
            // 완료 기록 화면에서는 새 할 일이 안 보이므로 오늘로 옮긴다.
            sidebar = .smart(.today)
            item.whenDate = QuickDate.today.date(today: today, calendar: calendar)
        case .unclassified:
            break
        }
        // 저장 전 ID는 임시값이라 저장 후 바뀐다. 먼저 저장해 영구 ID로 선택한다.
        do {
            try context.save()
        } catch {
            assertionFailure("저장 실패: \(error)")  // 디버그 빌드에서만 멈춘다
        }
        selectedItemID = item.persistentModelID
        return item
    }
}
