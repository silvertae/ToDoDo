import CoreGraphics
import Foundation
import SwiftData
import Observation

/// 사이드바에서 고른 항목. 그룹·태그는 모델 자체 대신 고유 식별자(PersistentIdentifier)를 담는다.
/// Hashable: 값 비교·선택 상태 비교에 쓸 수 있게 한다.
enum SidebarSelection: Hashable {
    case smart(SmartList)
    case group(PersistentIdentifier)
    case project(PersistentIdentifier)
    case unclassified
    case tag(PersistentIdentifier)
}

/// 화면 전체가 공유하는 상태. @Observable: 값이 바뀌면 이 값을 읽는 뷰만 다시 그려진다.
@Observable
final class AppState {
    var sidebarGroupFrames: [PersistentIdentifier: CGRect] = [:]
    var sidebarDropBounds: CGRect = .null
    var liftedTask: LiftedTask?

    var taskGroupDropTarget: PersistentIdentifier?

    func groupDropTarget(at point: CGPoint) -> PersistentIdentifier? {
        guard sidebarDropBounds.contains(point) else { return nil }
        return sidebarGroupFrames.first { $0.value.contains(point) }?.key
    }

    @discardableResult
    func moveDroppedTask(_ source: PersistentIdentifier, to target: PersistentIdentifier,
                         in context: ModelContext, commit: Persistence.Commit = Persistence.commit) -> Bool {
        let task = FetchDescriptor<TodoItem>(predicate: #Predicate {
            $0.persistentModelID == source && $0.deletedAt == nil
        })
        let group = FetchDescriptor<TodoGroup>(predicate: #Predicate { $0.persistentModelID == target })
        guard let item = try? context.fetch(task).first,
              let destination = try? context.fetch(group).first else { return false }
        return moveItem(item, to: .group(destination), in: context, commit: commit)
    }

    @discardableResult
    func moveItem(_ item: TodoItem, to location: TaskLocation, in context: ModelContext,
                  commit: Persistence.Commit) -> Bool {
        let previousGroup = item.group
        let previousProject = item.project
        let previousOrder = item.manualOrder
        let moved = switch location {
        case .unclassified: ItemActions.moveToGroup(item, to: nil)
        case .group(let group): ItemActions.moveToGroup(item, to: group)
        case .project(let project): ItemActions.moveToProject(item, to: project)
        }
        guard moved else { return false }
        guard Persistence.save(context, commit: commit) else {
            item.project = previousProject
            item.group = previousGroup
            item.manualOrder = previousOrder
            return false
        }
        return true
    }

    var sidebar: SidebarSelection = .smart(.today) {
        didSet {
            guard sidebar != oldValue else { return }
            selectedTagFilter = nil
            upcomingDay = nil
        }
    }
    var selectedTagFilter: TaskTagFilter.Option?
    var upcomingDay: Date?

    func toggleTagFilter(_ tag: TodoTag) {
        let option = TaskTagFilter.Option(tag)
        selectedTagFilter = selectedTagFilter?.id == option.id ? nil : option
    }
    var selectedItemID: PersistentIdentifier?
    /// 방금 만든 할 일의 ID. 상세 화면이 이 ID와 같은 할 일을 열 때만 제목 입력 칸을 연다 (한 번 쓰면 비운다).
    var titleEditRequestID: PersistentIdentifier?
    var today: Date
    /// 테스트에서는 서울 시간대 달력을 넣는다.
    var calendar: Calendar = .current
    /// 저장 동작. 테스트가 실패하는 동작으로 바꿔 끼운다.
    var commit: Persistence.Commit = Persistence.commit
    @ObservationIgnored weak var undoManager: UndoManager?

    init(today: Date = Date()) {
        self.today = today
    }

    /// 날이 바뀌었을 때만 today를 바꾼다 (같은 날이면 그대로 → 불필요한 다시 그리기 없음).
    func refreshToday(now: Date = Date()) {
        if !calendar.isDate(now, inSameDayAs: today) {
            today = now
        }
    }

    /// 화면 아래에 띄우는 "되돌리기" 알림의 내용.
    /// enum의 case에 값을 붙일 수 있다(연관값). JS의 { type: "completed", itemID, stamp } 같은 꼴.
    enum UndoToast: Equatable {
        case completed(itemID: PersistentIdentifier, stamp: Date)
        case checklist(id: PersistentIdentifier, checked: Bool)
        case deleted(itemID: PersistentIdentifier)
        /// "저장하지 못했습니다" (되돌리기 버튼 없음)
        case saveFailed
    }

    /// 상세 패널에서 열려 있는 팝오버. (작업 4가 열고 닫는다.)
    enum DetailPopover {
        case deadline, group
    }

    var undoToast: UndoToast?
    /// 알림을 새로 띄울 때마다 1씩 늘린다. 같은 내용의 알림이 연달아 떠도
    /// 화면이 "새 알림"으로 알아보고 5초 타이머를 다시 시작하게 하는 번호다.
    var undoToastSerial: Int = 0
    /// 값이 바뀌면 목록이 키보드 포커스를 가져간다. 숫자 자체는 의미 없고 "바뀌었다"는 신호다.
    var listFocusRequest: Int = 0
    var detailPopover: DetailPopover?
    /// ⌘K 검색 창이 떠 있는지.
    var isSearchPresented = false
    /// 가운데 목록에서 제목을 그 자리에서 고치는 중인 할 일. nil이면 편집 중 아님.
    /// 편집 중에는 목록 단축키(Space·⌘⌫·↑↓)와 "할 일" 메뉴 단축키를 끈다.
    var editingTitleItemID: PersistentIdentifier?

    var isEditingListTitle: Bool { editingTitleItemID != nil }

    /// 가운데 목록에 지금 보이는 줄 순서. TaskListView가 그릴 때마다 맞춰 둔다(Space·⌘⌫와 같은 계산).
    var visibleOrder: [PersistentIdentifier] = []
    /// 선택한 할 일이 지금 목록에 보이는지. 아니면 할 일 메뉴 단축키를 끈다(선택·상세 패널은 그대로).
    var isSelectionVisible: Bool { KeyboardNavigation.isVisible(selectedItemID, in: visibleOrder) }

    func requestListFocus() {
        listFocusRequest &+= 1  // &+=: 넘쳐도 멈추지 않고 돌아가는 덧셈
    }

    /// 검색 결과를 연다: 목록을 옮기고, 할 일이면 선택하고(목적지만이면 선택을 비우고), 창을 닫고 목록에 포커스를 준다.
    func openSearchResult(_ destination: SidebarSelection, itemID: PersistentIdentifier?) {
        sidebar = destination
        selectedTagFilter = nil
        upcomingDay = nil
        selectedItemID = itemID
        isSearchPresented = false
        requestListFocus()
    }

    var rules: ListRules { ListRules(today: today, calendar: calendar) }
    var dueText: DueText { DueText(today: today, calendar: calendar) }

    /// 선택한 그룹·태그가 사라졌으면 오늘로 돌아간다.
    func validateSidebar(groups: [TodoGroup], tags: [TodoTag], projects: [TodoProject] = []) {
        if let id = selectedTagFilter?.id, !tags.contains(where: { $0.persistentModelID == id }) {
            selectedTagFilter = nil
        }
        switch sidebar {
        case .group(let id):
            if !groups.contains(where: { $0.persistentModelID == id }) { sidebar = .smart(.today) }
        case .project(let id):
            if !projects.contains(where: { $0.persistentModelID == id }) { sidebar = .smart(.today) }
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
        save(context)
    }

    /// 지금 사이드바 선택에 맞는 기본값으로 새 할 일을 만들고 선택한다.
    /// groups/tags: 선택된 식별자를 실제 모델로 찾기 위한 목록.
    @discardableResult
    func makeNewItem(in context: ModelContext, groups: [TodoGroup], tags: [TodoTag],
                     projects: [TodoProject] = []) -> TodoItem {
        let item = TodoItem()
        context.insert(item)
        switch sidebar {
        case .smart(.today):
            item.whenDate = QuickDate.today.date(today: today, calendar: calendar)  // 시각 없이 날짜만
        case .smart(.pinned):
            item.isPinned = true
        case .smart(.someday):
            ItemActions.setWhen(item, date: nil, isSomeday: true)
        case .group(let id):
            item.group = groups.first { $0.persistentModelID == id }
        case .project(let id):
            if let project = projects.first(where: { $0.persistentModelID == id }) {
                ItemActions.moveToProject(item, to: project)
            }
        case .tag(let id):
            if let tag = tags.first(where: { $0.persistentModelID == id }) {
                item.tags = [tag]
            }
        case .smart(.upcoming):
            item.whenDate = upcomingDay ?? QuickDate.tomorrow.date(today: today, calendar: calendar)
        case .smart(.logbook), .smart(.trash):
            // 완료 기록과 휴지통에서 새 할 일을 만들면 오늘로 옮긴다.
            sidebar = .smart(.today)
            item.whenDate = QuickDate.today.date(today: today, calendar: calendar)
        case .unclassified:
            break
        }
        if let id = selectedTagFilter?.id {
            if let tag = tags.first(where: { $0.persistentModelID == id }) {
                if !(item.tags ?? []).contains(where: { $0.persistentModelID == id }) {
                    item.tags = (item.tags ?? []) + [tag]
                }
            } else {
                selectedTagFilter = nil
            }
        }
        // 저장 전 ID는 임시값이라 저장 후 바뀐다. 먼저 저장해 영구 ID로 선택한다.
        // (실패하면 토스트가 뜨고, 할 일은 임시 ID로 선택된 채 다음 저장을 기다린다)
        save(context)
        selectedItemID = item.persistentModelID
        titleEditRequestID = item.persistentModelID
        return item
    }

    // MARK: - 완료·삭제·되돌리기

    /// 완료를 토글하고 저장한다. order: 지금 목록에 보이는 순서(다음 선택 계산용).
    /// 완료하든 완료 취소하든(Logbook) 그 줄은 목록에서 빠지므로, 선택돼 있었으면 옆 줄로 옮긴다.
    func toggleComplete(_ item: TodoItem, order: [PersistentIdentifier], in context: ModelContext) {
        let id = item.persistentModelID
        let previous = item.completedAt
        let stamp = ItemActions.toggleComplete(item, now: Date())
        guard save(context) else {
            item.completedAt = previous
            return
        }
        if selectedItemID == id {
            selectedItemID = KeyboardNavigation.selectionAfterRemoving(id, from: order)
        }
        registerUndo(.completion(id, expected: stamp, restore: previous, scope: undoScope), in: context)
        if let stamp {
            undoToast = .completed(itemID: id, stamp: stamp)
            undoToastSerial &+= 1
        } else {
            // 완료를 취소했으면 이전 완료 알림은 더 이상 맞지 않으므로 닫는다.
            undoToast = nil
        }
    }

    func toggleChecklist(_ subtask: Subtask, in context: ModelContext) {
        let previous = subtask.isDone
        subtask.isDone = !previous
        guard save(context) else {
            subtask.isDone = previous
            return
        }
        let id = subtask.persistentModelID
        registerUndo(.checklist(id, expected: !previous, restore: previous), in: context)
        undoToast = .checklist(id: id, checked: !previous)
        undoToastSerial &+= 1
    }

    private enum CompletionUndo {
        case completion(PersistentIdentifier, expected: Date?, restore: Date?, scope: UndoScope)
        case checklist(PersistentIdentifier, expected: Bool, restore: Bool)

        var actionName: String {
            switch self {
            case .completion: "할 일 완료 상태 변경"
            case .checklist: "체크리스트 변경"
            }
        }
    }

    private struct UndoScope: Equatable {
        let list: SidebarSelection
        let tag: PersistentIdentifier?
        let day: Date?
    }

    private var undoScope: UndoScope {
        UndoScope(list: sidebar, tag: selectedTagFilter?.id, day: upcomingDay)
    }

    private func registerUndo(_ change: CompletionUndo, in context: ModelContext) {
        guard let undoManager else { return }
        undoManager.registerUndo(withTarget: self) { state in
            MainActor.assumeIsolated {
                state.applyUndo(change, in: context)
            }
        }
        undoManager.setActionName(change.actionName)
    }

    private func applyUndo(_ change: CompletionUndo, in context: ModelContext, recordInverse: Bool = true) {
        switch change {
        case .completion(let id, let expected, let restore, let scope):
            guard let item = findItem(id, in: context), item.deletedAt == nil,
                  item.completedAt == expected else { return }
            item.completedAt = restore
            guard save(context) else {
                item.completedAt = expected
                return
            }
            if restore == nil, scope == undoScope {
                selectedItemID = id
            } else if selectedItemID == id,
                      (sidebar == .smart(.logbook)) != (restore != nil) {
                selectedItemID = KeyboardNavigation.selectionAfterRemoving(id, from: visibleOrder)
            }
            if recordInverse {
                registerUndo(.completion(id, expected: restore, restore: expected, scope: scope), in: context)
            }
            if let expected, undoToast == .completed(itemID: id, stamp: expected) { undoToast = nil }
        case .checklist(let id, let expected, let restore):
            let descriptor = FetchDescriptor<Subtask>(predicate: #Predicate { $0.persistentModelID == id })
            guard let subtask = try? context.fetch(descriptor).first,
                  let parent = subtask.item, parent.deletedAt == nil,
                  subtask.isDone == expected else { return }
            subtask.isDone = restore
            guard save(context) else {
                subtask.isDone = expected
                return
            }
            if recordInverse {
                registerUndo(.checklist(id, expected: restore, restore: expected), in: context)
            }
            if undoToast == .checklist(id: id, checked: expected) { undoToast = nil }
        }
    }

    func delete(_ item: TodoItem, order: [PersistentIdentifier], in context: ModelContext) {
        guard ItemDeletion.moveToTrash(item, in: context, commit: commit) else { return }
        let id = item.persistentModelID
        if selectedItemID == id {
            selectedItemID = KeyboardNavigation.selectionAfterRemoving(id, from: order)
        }
        undoToast = .deleted(itemID: id)
        undoToastSerial &+= 1
    }

    func restore(_ items: [TodoItem], in context: ModelContext) {
        guard ItemDeletion.restore(items, in: context, commit: commit) else { return }
        if case .deleted(let id) = undoToast,
           items.contains(where: { $0.persistentModelID == id }) {
            undoToast = nil
        }
    }

    func emptyTrash(in context: ModelContext) {
        guard ItemDeletion.emptyTrash(in: context, commit: commit) else { return }
        if case .deleted = undoToast { undoToast = nil }
    }

    /// 토스트가 가리키는 작업을 되돌린다. 앱의 완료 기록은 편집 메뉴와 공유한다.
    func undo(in context: ModelContext) {
        switch undoToast {
        case .completed(let itemID, let stamp):
            undoCompletionToast(.completion(itemID, expected: stamp, restore: nil, scope: undoScope), in: context)
        case .checklist(let id, let checked):
            undoCompletionToast(.checklist(id, expected: checked, restore: !checked), in: context)
        case .deleted(let itemID):
            if let item = findItem(itemID, in: context),
               ItemDeletion.restore([item], in: context, commit: commit) {
                selectedItemID = itemID
            }
        case .saveFailed, nil:
            // 저장 실패 알림에는 되돌릴 것이 없다
            break
        }
        undoToast = nil
    }

    private func undoCompletionToast(_ change: CompletionUndo, in context: ModelContext) {
        if let undoManager, undoManager.canUndo, undoManager.undoActionName == change.actionName {
            undoManager.undo()
        } else {
            applyUndo(change, in: context, recordInverse: false)
        }
    }

    func sendToToday(_ item: TodoItem, in context: ModelContext) {
        ItemActions.sendToToday(item, today: today, calendar: calendar)
        save(context)
    }

    func togglePin(_ item: TodoItem, in context: ModelContext) {
        ItemActions.togglePin(item)
        save(context)
    }

    /// 목록에서 고친 제목을 확정한다. 공백만이면 원래 제목 그대로(저장 안 함).
    func renameItem(_ item: TodoItem, to raw: String, in context: ModelContext) {
        if TitleEditing.rename(item, to: raw) {
            save(context)
        }
    }

    /// "저장하지 못했습니다" 알림을 띄운다. 같은 알림이 연달아 떠도 번호를 늘려 타이머를 새로 시작한다.
    /// RootView가 Persistence.saveDidFail을 받아 부른다(여기서 직접 부르지 않아 두 번 뜨지 않는다).
    func showSaveFailure() {
        undoToast = .saveFailed
        undoToastSerial &+= 1
    }

    /// ID로 할 일을 찾는다. model(for:)는 지워진 객체를 돌려줄 수 있어 fetch로 찾는다.
    private func findItem(_ id: PersistentIdentifier, in context: ModelContext) -> TodoItem? {
        var descriptor = FetchDescriptor<TodoItem>(predicate: #Predicate { $0.persistentModelID == id })
        descriptor.fetchLimit = 1
        return (try? context.fetch(descriptor))?.first
    }

    /// 저장하고 성공 여부를 돌려준다. 실패하면 Persistence가 saveDidFail을 게시한다.
    @discardableResult
    private func save(_ context: ModelContext) -> Bool {
        Persistence.save(context, commit: commit)
    }
}

struct LiftedTask {
    let id: PersistentIdentifier
    let title: String
    var pointer: CGPoint
}
