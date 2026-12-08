import SwiftUI
import SwiftData

/// 가운데 목록: 날짜·제목·새 할 일 버튼 → 카드 안의 할 일들 → 단축키 안내 줄.
struct TaskListView: View {
    var onAddItem: (() -> Void)? = nil
    @Binding var inlineEditor: InlineTaskEditor?
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query private var items: [TodoItem]
    @Query(sort: \TodoGroup.order) private var groups: [TodoGroup]
    @Query private var projects: [TodoProject]
    @Query private var tags: [TodoTag]

    /// 목록이 키보드 포커스를 가졌는지. @FocusState: 포커스를 읽고 바꿀 수 있는 상태.
    @FocusState private var isListFocused: Bool
    @State private var confirmsEmptyTrash = false
    @State private var insertion: TaskListInsertion?
    @State private var reorderFrames: [PersistentIdentifier: CGRect] = [:]
    @GestureState private var handleDragID: PersistentIdentifier?
    @State private var draggedRow: (id: PersistentIdentifier, height: CGFloat)?
    @State private var trashSelection: Set<PersistentIdentifier> = []
    @State private var expandedMonths: Set<Date> = []
    @State private var selectedOccurrence: RowAnchor?

    private var isTrash: Bool { appState.sidebar == .smart(.trash) }
    private var isUpcoming: Bool { appState.sidebar == .smart(.upcoming) }
    private var handlesListShortcuts: Bool {
        isListFocused && !appState.isSearchPresented && !TaskShortcutFocus.isEditingText
    }

    var body: some View {
        @Bindable var state = appState
        // 구역은 화면을 그릴 때 한 번만 계산해 줄·키·메뉴가 같은 순서를 함께 쓴다.
        let tagID = state.selectedTagFilter?.id
        let baseSections = isUpcoming ? [] : TaskListSections.make(
            selection: state.sidebar, items: items, groups: groups, tags: tags,
            rules: state.rules, dueText: state.dueText)
        let baseAgenda = isUpcoming ? UpcomingAgenda(items: items, today: state.today, calendar: state.calendar) : nil
        let agenda = tagID == nil ? baseAgenda : baseAgenda.map { _ in
            UpcomingAgenda(items: TaskTagFilter.items(items, matching: tagID),
                           today: state.today, calendar: state.calendar)
        }
        let tagCandidates = baseAgenda?.days.flatMap(\.items) ?? baseSections.flatMap(\.items)
        let options = isTrash ? [] : TaskTagFilter.tags(in: tagCandidates, including: state.selectedTagFilter)
        let days = agenda.map(visibleDays) ?? []
        let sections = agenda == nil
            ? baseSections.map { TaskListSection(id: $0.id, title: $0.title, items: TaskTagFilter.items($0.items, matching: tagID)) }
            : days.map(agendaSection)
        let order = isTrash ? [] : TaskListSections.visibleOrder(sections)
        let editor = inlineEditor.flatMap {
            $0.isCurrent(selection: appState.selectedItemID, list: appState.sidebar, visibleOrder: order) ? $0 : nil
        }
        let trashed = isTrash ? sections.flatMap(\.items) : []
        VStack(alignment: .leading, spacing: 0) {
            header(trashCount: trashed.count)
            if !options.isEmpty {
                TaskTagFilterBar(tags: options, selectedTag: $state.selectedTagFilter)
                    .padding(.horizontal, Metrics.s24)
                    .padding(.bottom, Metrics.s12)
            }
            if !trashed.isEmpty {
                let selected = trashed.filter { trashSelection.contains($0.persistentModelID) }
                Button(selected.isEmpty ? "선택한 할 일 복원" : "선택한 할 일 \(selected.count)개 복원") {
                    appState.restore(selected, in: modelContext)
                }
                .disabled(selected.isEmpty)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.horizontal, Metrics.s32)
                .padding(.bottom, Metrics.s8)
            }
            taskScroll(sections: sections, order: order, trashed: trashed, editor: editor,
                       agenda: agenda, days: days, selectedDay: $state.upcomingDay)
            if !isTrash { ShortcutHintBar(completedToday: completedTodayCount) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.bg)
        .confirmationDialog("휴지통을 비울까요?", isPresented: $confirmsEmptyTrash, titleVisibility: .visible) {
            Button("휴지통 비우기", role: .destructive) {
                guard isTrash else { return }
                appState.emptyTrash(in: modelContext)
            }
            Button("취소", role: .cancel) {}
        } message: {
            Text("휴지통의 할 일과 하위 할 일이 영구 삭제됩니다. 삭제 후에는 복원할 수 없습니다.")
        }
        // 다른 화면(사이드바·상세 등)이 목록 포커스를 요청하면 가져온다.
        .onChange(of: appState.listFocusRequest) {
            isListFocused = true
        }
        .onChange(of: trashed.map(\.persistentModelID)) { _, ids in
            trashSelection.formIntersection(ids)
        }
        // 목록(사이드바)이 바뀌면 새 목록에 보이지 않는 선택을 푼다 (⌘1~4·사이드바 클릭·그룹 만들기/지우기 모두).
        // onChange 안의 order는 새 목록으로 다시 그린 이번 body의 값이다.
        .onChange(of: appState.sidebar) {
            clearReorderPreview()
            reorderFrames.removeAll()
            selectedOccurrence = nil
            expandedMonths.removeAll()
            trashSelection.removeAll()
            let kept = KeyboardNavigation.selectionAfterListChange(appState.selectedItemID, in: order)
            if kept != appState.selectedItemID { appState.selectedItemID = kept }  // 바뀔 때만 써서 불필요한 다시 그리기를 막는다
        }
        .onChange(of: appState.selectedTagFilter?.id) { pruneSelection(for: order) }
        .onChange(of: appState.upcomingDay) {
            selectedOccurrence = nil
            pruneSelection(for: order)
        }
        .onChange(of: expandedMonths) { pruneSelection(for: order) }
        .onChange(of: editor?.itemID) { previous, current in
            if current == nil, let previous, previous == inlineEditor?.itemID {
                closeEditor(returnFocus: false)
            }
        }
        .onChange(of: appState.titleEditRequestID, initial: true) { _, id in
            guard let id else { return }
            appState.titleEditRequestID = nil
            if id == appState.selectedItemID { openEditor(for: id, revealsRow: true) }
        }
        // 보이는 줄 순서를 AppState에 알려 메뉴 단축키가 보이는 할 일에만 켜지게 한다.
        // initial: true — 처음 나타날 때도 한 번 맞춘다. 순서가 바뀔 때만(완료·날짜 변경·자정 등) 다시 쓴다.
        .onChange(of: order, initial: true) {
            appState.visibleOrder = order
        }
    }

    private func taskScroll(sections: [TaskListSection], order: [PersistentIdentifier],
                            trashed: [TodoItem], editor: InlineTaskEditor?, agenda: UpcomingAgenda?,
                            days: [UpcomingAgenda.Day], selectedDay: Binding<Date?>) -> some View {
        ScrollViewReader { proxy in
            let scroll = ScrollView {
                if !trashed.isEmpty {
                    trashCard(trashed)
                        .padding(.horizontal, Metrics.s24)
                        .padding(.bottom, Metrics.s16)
                } else if let agenda {
                    upcomingContent(agenda, days: days, order: order, editor: editor,
                                    selectedDay: selectedDay)
                        .padding(.horizontal, Metrics.s24)
                        .padding(.bottom, Metrics.s16)
                } else if order.isEmpty {
                    Text(isTrash ? "휴지통이 비어 있습니다" : "할 일이 없습니다")
                        .font(Typography.sidebarItem)
                        .foregroundStyle(Theme.subtle)
                        .frame(maxWidth: .infinity)
                        .padding(.top, Metrics.s32)
                } else {
                    card(sections, order: order, editor: editor)
                        .id(appState.sidebar)
                        .padding(.horizontal, Metrics.s24)
                        .padding(.bottom, Metrics.s16)
                }
            }
            // 목록이 키 입력을 받을 수 있게 한다. 다른 곳의 글자 칸에 포커스가 있으면 키는 그쪽으로 간다.
            // 알림이 떠 있는 동안 스크롤 끝에 여백을 둬 마지막 줄을 가리지 않게 한다.
            .contentMargins(.bottom, appState.undoToast == nil ? 0 : Metrics.s32 + Metrics.s16, for: .scrollContent)
            .contentMargins(.trailing, Metrics.s8, for: .scrollIndicators)
            .animation(Motion.standard(reduceMotion: reduceMotion), value: appState.undoToast == nil)
            .focusable()
            .focused($isListFocused)
            // 시스템 포커스 링은 그리지 않는다. 선택된 줄의 테두리가 그 역할을 한다.
            .focusEffectDisabled()
            scroll
            // onKeyPress: 포커스가 이 뷰(또는 안쪽)에 있을 때만 불린다.
            // .handled는 키를 여기서 소비, .ignored는 다른 곳(메뉴 단축키 등)으로 넘긴다.
            // 목록 자체에 포커스가 있을 때만 처리해 카드 안의 입력칸과 버튼에 키가 전달되게 한다.
            .onKeyPress(.downArrow) {
                guard handlesListShortcuts else { return .ignored }
                return moveSelection(to: KeyboardNavigation.next(after: appState.selectedItemID, in: order), proxy: proxy)
            }
            .onKeyPress(.upArrow) {
                guard handlesListShortcuts else { return .ignored }
                return moveSelection(to: KeyboardNavigation.previous(before: appState.selectedItemID, in: order), proxy: proxy)
            }
            // phases: .down — 누르고 있어도 반복 입력은 받지 않는다(여러 개가 한꺼번에 완료되지 않게).
            // ↑↓는 반복을 허용해 누르고 있으면 계속 움직인다.
            .onKeyPress(.space, phases: .down) { _ in
                guard handlesListShortcuts,
                      !isTrash, let item = selectedItem(in: sections) else { return .ignored }
                toggleComplete(item, order: order)
                return .handled
            }
            // macOS의 Delete(⌫) 키는 KeyEquivalent.delete다. ⌘와 함께 눌렸을 때만 지운다.
            .onKeyPress(.delete, phases: .down) { press in
                guard handlesListShortcuts,
                      press.modifiers.contains(.command),
                      !isTrash, let item = selectedItem(in: sections) else { return .ignored }
                delete(item, order: order)
                return .handled
            }
            .onKeyPress(.return, phases: .down) { press in
                guard handlesListShortcuts, press.modifiers.isEmpty,
                      !isTrash, let item = selectedItem(in: sections), editor == nil else { return .ignored }
                openEditor(for: item.persistentModelID)
                return .handled
            }
            .onKeyPress(.escape, phases: .down) { _ in
                guard handlesListShortcuts, editor != nil else { return .ignored }
                closeEditor()
                return .handled
            }
            .onChange(of: editor, initial: true) { _, current in
                // 새 할 일이나 메뉴 명령은 화면 밖의 줄을 열 수도 있다.
                if let current, current.revealsRow { proxy.scrollTo(RowAnchor.item(current.itemID), anchor: .top) }
            }
            .onChange(of: appState.selectedItemID) { _, id in
                if let id, order.contains(id) {
                    proxy.scrollTo(selectedOccurrence ?? RowAnchor.item(id))
                }
            }
            .overlay(alignment: .bottom) { undoToast }
        }
    }

    private enum RowAnchor: Hashable {
        case item(PersistentIdentifier)
        case occurrence(PersistentIdentifier, Date)
    }

    private func pruneSelection(for order: [PersistentIdentifier]) {
        clearReorderPreview()
        if let selected = appState.selectedItemID, !order.contains(selected) {
            appState.selectedItemID = nil
        }
    }

    private func visibleDays(_ agenda: UpcomingAgenda) -> [UpcomingAgenda.Day] {
        if let day = appState.upcomingDay {
            return agenda.day(on: day).map { [$0] } ?? []
        }
        return agenda.nearDays + agenda.futureMonths
            .filter { expandedMonths.contains($0.date) }
            .flatMap(\.days)
    }

    private func agendaSection(_ day: UpcomingAgenda.Day) -> TaskListSection {
        TaskListSection(id: "\(day.id.timeIntervalSince1970)",
                        title: appState.dueText.detailWhen(day.date), items: day.items)
    }

    private func upcomingContent(_ agenda: UpcomingAgenda, days: [UpcomingAgenda.Day],
                                 order: [PersistentIdentifier], editor: InlineTaskEditor?,
                                 selectedDay: Binding<Date?>) -> some View {
        let primaryDays = Dictionary(days.flatMap { day in
            day.items.map { ($0.persistentModelID, day.date) }
        }, uniquingKeysWith: { first, _ in first })
        return LazyVStack(alignment: .leading, spacing: Metrics.s12) {
            UpcomingCalendarView(today: appState.today, calendar: appState.calendar,
                                 countsByDay: agenda.countsByDay, selectedDay: selectedDay)
            if appState.upcomingDay != nil {
                ForEach(days) { day in
                    card([agendaSection(day)], order: order, editor: editor,
                         agendaDay: day, primaryDays: primaryDays)
                }
            } else {
                ForEach(agenda.nearDays) { day in
                    card([agendaSection(day)], order: order, editor: editor,
                         agendaDay: day, primaryDays: primaryDays)
                }
                ForEach(agenda.futureMonths) { month in
                    UpcomingMonthDisclosure(month: month, calendar: appState.calendar,
                                            isExpanded: Binding(
                                                get: { expandedMonths.contains(month.date) },
                                                set: { expanded in
                                                    if expanded { expandedMonths.insert(month.date) }
                                                    else { expandedMonths.remove(month.date) }
                                                }
                                            ))
                    if expandedMonths.contains(month.date) {
                        ForEach(month.days) { day in
                            card([agendaSection(day)], order: order, editor: editor,
                                 agendaDay: day, primaryDays: primaryDays)
                        }
                    }
                }
            }
            if appState.upcomingDay == nil ? agenda.days.isEmpty : days.isEmpty {
                Text(appState.upcomingDay == nil ? "다가오는 일정이 없습니다" : "이 날에는 일정이 없습니다")
                    .font(Typography.sidebarItem)
                    .foregroundStyle(Theme.subtle)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Metrics.s16)
            }
        }
    }

    // MARK: - 머리글

    private func header(trashCount: Int) -> some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: Metrics.s4) {
                Text(dateText)
                    .font(Typography.sidebarItem.weight(.medium))
                    .tracking(Typography.sectionLabelTracking)
                    .foregroundStyle(Theme.subtle)
                Text(listTitle)
                    .font(Typography.listTitle)
                    .tracking(Typography.listTitleTracking)
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
            }
            Spacer()
            if isTrash {
                Button("휴지통 비우기", role: .destructive) { confirmsEmptyTrash = true }
                    .disabled(trashCount == 0)
            } else {
                Button(action: onAddItem ?? addItem) {
                    HStack(spacing: Metrics.s4) {
                        Text("새 할 일").font(Typography.taskTitle.weight(.medium))
                        Text("⌘N").font(Typography.mono).opacity(0.8)
                    }
                    .foregroundStyle(Theme.onAccent)
                    .padding(.horizontal, Metrics.s12)
                    .padding(.vertical, Metrics.s8)
                    .background(Theme.accent, in: RoundedRectangle(cornerRadius: Metrics.radiusControl))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, Metrics.s32)
        .padding(.top, Metrics.s32)
        .padding(.bottom, Metrics.s24)
    }

    // "12월 2일 수요일"
    private var dateText: String {
        let style = Date.VerbatimFormatStyle(
            format: "\(month: .defaultDigits)월 \(day: .defaultDigits)일 \(weekday: .wide)",
            locale: Locale(identifier: "ko_KR"),
            timeZone: appState.calendar.timeZone,
            calendar: appState.calendar)
        return appState.today.formatted(style)
    }

    private var listTitle: String {
        switch appState.sidebar {
        case .smart(let list):
            return list.title
        case .group(let id):
            return groups.first { $0.persistentModelID == id }?.name ?? "그룹"
        case .project(let id):
            return projects.first { $0.persistentModelID == id }?.name ?? "프로젝트"
        case .unclassified:
            return "미분류"
        case .tag(let id):
            return tags.first { $0.persistentModelID == id }.map { "#\($0.name)" } ?? "태그"
        }
    }

    // MARK: - 카드

    private func trashCard(_ items: [TodoItem]) -> some View {
        LazyVStack(spacing: 0) {
            ForEach(items) { item in
                let id = item.persistentModelID
                HStack(spacing: Metrics.s12) {
                    Toggle("\(item.displayTitle) 선택", isOn: Binding(
                        get: { trashSelection.contains(id) },
                        set: { selected in
                            if selected { trashSelection.insert(id) }
                            else { trashSelection.remove(id) }
                        }
                    ))
                    .toggleStyle(.checkbox)
                    .labelsHidden()
                    VStack(alignment: .leading, spacing: Metrics.s4) {
                        Text(item.displayTitle)
                            .font(Typography.taskTitle)
                            .foregroundStyle(Theme.ink)
                            .lineLimit(1)
                        if let deletedAt = item.deletedAt {
                            Text("삭제일 " + deletedAt.formatted(date: .abbreviated, time: .omitted))
                                .font(Typography.caption)
                                .foregroundStyle(Theme.subtle)
                        }
                    }
                    Spacer(minLength: 0)
                    Button("복원") { appState.restore([item], in: modelContext) }
                        .accessibilityLabel("\(item.displayTitle) 복원")
                }
                .padding(.horizontal, Metrics.s16)
                .padding(.vertical, Metrics.s12)
                if item.persistentModelID != items.last?.persistentModelID {
                    Divider()
                }
            }
        }
        .background(Theme.card, in: RoundedRectangle(cornerRadius: Metrics.radiusCard))
        .overlay(RoundedRectangle(cornerRadius: Metrics.radiusCard).strokeBorder(Theme.line))
    }

    private func card(_ sections: [TaskListSection], order: [PersistentIdentifier], editor: InlineTaskEditor?,
                      agendaDay: UpcomingAgenda.Day? = nil,
                      primaryDays: [PersistentIdentifier: Date] = [:]) -> some View {
        let visible = sections.filter { !$0.items.isEmpty }
        // 카드 맨 위에 그려지는 줄 (첫 구역에 제목이 있으면 제목이 맨 위라 없음)과 맨 아래 줄
        let topID = visible.first?.title == nil ? visible.first?.items.first?.persistentModelID : nil
        let bottomID = visible.last?.items.last?.persistentModelID
        // 선택 줄 바로 위·아래 구분선은 숨긴다 (라벤더 테두리에 회색 선이 붙어 겹선이 되지 않게).
        // 구분선은 "줄 뒤"에 그리므로 선택 줄 자신과 바로 위 줄의 구분선이 대상이다.
        let selection = appState.sidebar
        let canReorder = TaskReorder.supports(selection) && appState.selectedTagFilter == nil
        let selectedID = appState.selectedItemID
        let aboveSelectedID = Self.rowAbove(selectedID, in: visible)
        // LazyVStack: 화면에 보이는 줄만 만든다 (할 일이 많아도 빠르게)
        return LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(visible) { section in
                if let title = section.title {
                    Text(title)
                        .font(Typography.caption.weight(.medium))
                        .tracking(Typography.sectionLabelTracking)
                        .foregroundStyle(Theme.subtle)
                        .padding(.horizontal, Metrics.s16)
                        .padding(.top, Metrics.s12)
                        .padding(.bottom, Metrics.s4)
                }
                let preview = reorderPreview(for: section.items)
                let rowHeight = draggedRow?.height ?? 0
                ForEach(Array(section.items.enumerated()), id: \.element.persistentModelID) { index, item in
                    let id = item.persistentModelID
                    let secondaryDate = agendaDay.flatMap { primaryDays[id] == $0.date ? nil : $0.date }
                    let anchor = secondaryDate.map { RowAnchor.occurrence(id, $0) } ?? .item(id)
                    let isSelectedRow = selectedID == id && (selectedOccurrence ?? .item(id)) == anchor
                    let rowEditor = isSelectedRow && editor?.itemID == id ? editor : nil
                    let canReorderRow = canReorder && secondaryDate == nil
                    let agendaEntry = agendaDay?.entries[index]
                    let agendaLabel = agendaEntry.map { entry in
                        entry.isScheduled && entry.isDeadline ? "실행 · 마감" : entry.isDeadline ? "마감" : "실행"
                    }
                    let canDrag = canReorderRow && rowEditor == nil
                    let targetPlacement = insertion?.targetID == id ? insertion?.placement : nil
                    let shift = CGFloat(preview?.shift(for: index) ?? 0) * rowHeight
                    let hidesRow = preview?.sourceIndex == index
                    let rowOpacity = hidesRow ? 0.0 : handleDragID == id ? 0.25 : 1.0
                    TaskRowView(item: item,
                                isSelected: isSelectedRow,
                                order: order,
                                roundsTop: id == topID,
                                roundsBottom: id == bottomID,
                                previewShift: shift,
                                showsReorderHandle: canReorderRow,
                                reorderOpacity: rowOpacity,
                                onReorderDrag: canDrag ? { height in
                                    if let height {
                                        if draggedRow?.id != id || draggedRow?.height != height + 1 {
                                            draggedRow = (id, height + 1)
                                        }
                                    } else if draggedRow?.id == id {
                                        clearReorderPreview()
                                    }
                                } : nil,
                                editor: rowEditor,
                                agendaLabel: agendaLabel,
                                onSelect: {
                                    selectedOccurrence = secondaryDate == nil ? nil : anchor
                                    appState.selectedItemID = id
                                    appState.requestListFocus()
                                },
                                onExpand: {
                                    selectedOccurrence = secondaryDate == nil ? nil : anchor
                                    openEditor(for: id)
                                },
                                onCollapse: { closeEditor() })
                        .modifier(TaskRowDropTarget(
                            enabled: canReorderRow, targetID: id, insertion: $insertion,
                            gap: preview.flatMap { preview in
                                targetPlacement.map {
                                    TaskRowDropTarget.Gap(placement: $0, height: rowHeight, movesDown: preview.movesDown)
                                }
                            },
                            move: { source, placement in
                                clearReorderPreview()
                                guard appState.sidebar == selection,
                                      !appState.isEditingListTitle else { return }
                                reorder(source, relativeTo: id, placement: placement, day: agendaDay?.date)
                            }
                        ))
                        .highPriorityGesture(reorderGesture(for: item, day: agendaDay?.date), isEnabled: canDrag)
                        .overlay(alignment: .leading) {
                            if canDrag {
                                reorderHandle(for: item, day: agendaDay?.date)
                                    .visualEffect { content, _ in
                                        content.opacity(rowOpacity).offset(y: shift)
                                    }
                            }
                        }
                        .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { frame in
                            if canReorderRow { reorderFrames[id] = frame }
                        }
                        .onDisappear {
                            if canReorderRow && appState.sidebar == selection { reorderFrames[id] = nil }
                        }
                        .id(anchor)
                        .contextMenu {
                            if rowEditor == nil {
                                rowMenu(item, order: order, siblings: canReorderRow ? section.items : nil, day: agendaDay?.date) {
                                    selectedOccurrence = secondaryDate == nil ? nil : anchor
                                    openEditor(for: id)
                                }
                            }
                        }
                        .transition(.opacity)
                    if id != bottomID {
                        let hidesLine = id == selectedID || id == aboveSelectedID || hidesRow
                        Rectangle().fill(hidesLine ? Color.clear : Theme.line)
                            .frame(height: 1)
                            .visualEffect { content, _ in content.offset(y: shift) }
                    }
                }
            }
        }
        .onChange(of: handleDragID) { previous, current in
            if current == nil, let previous, draggedRow?.id == previous {
                clearReorderPreview()
            }
        }
        .animation(Motion.standard(reduceMotion: reduceMotion), value: insertion)
        .animation(Motion.standard(reduceMotion: reduceMotion), value: editor?.itemID)
        // 줄들은 카드 가장자리까지 닿는다. clipShape: 카드 모서리 밖으로 나가는 줄 배경을 잘라 낸다.
        .clipShape(RoundedRectangle(cornerRadius: Metrics.radiusCard))
        // 카드 바탕과 회색 테두리는 줄들 "아래"(background)에 깐다.
        // 선택 줄의 불투명한 raise 바탕이 그 구간의 회색 테두리를 덮고, 그 위에 라벤더 테두리가 그려진다
        // → 라벤더가 카드 바깥 가장자리에 딱 맞고 회색 선과 겹치지 않는다.
        .background {
            // background { } 안의 뷰들은 ZStack처럼 차례로 겹쳐 그려진다.
            RoundedRectangle(cornerRadius: Metrics.radiusCard).fill(Theme.card)
            RoundedRectangle(cornerRadius: Metrics.radiusCard).strokeBorder(Theme.line)
        }
    }

    private func reorderHandle(for item: TodoItem, day: Date?) -> some View {
        Image(systemName: "line.3.horizontal")
            .font(.system(size: Metrics.s8, weight: .medium))
            .foregroundStyle(Theme.subtle)
            .frame(width: Metrics.s24, height: Metrics.s32)
            .contentShape(Rectangle())
            .help("끌어서 순서 변경")
            .accessibilityHidden(true)
            .gesture(reorderGesture(for: item, day: day))
    }

    private func reorderGesture(for item: TodoItem, day: Date?) -> some Gesture {
        let id = item.persistentModelID
        return DragGesture(minimumDistance: 4, coordinateSpace: .global)
            .updating($handleDragID) { _, state, _ in state = id }
            .onChanged { value in
                guard !appState.isEditingListTitle, let frame = reorderFrames[id] else { return }
                if draggedRow?.id != id { draggedRow = (id, frame.height + 1) }
                if appState.liftedTask?.id != id {
                    appState.liftedTask = LiftedTask(id: id, title: item.displayTitle, pointer: value.location)
                } else {
                    appState.liftedTask?.pointer = value.location
                }
                let group = appState.groupDropTarget(at: value.location)
                if appState.taskGroupDropTarget != group { appState.taskGroupDropTarget = group }
                insertion = group == nil ? handleInsertion(at: value.location) : nil
            }
            .onEnded { value in
                guard draggedRow?.id == id else { return }
                defer { clearReorderPreview() }
                if let group = appState.groupDropTarget(at: value.location) {
                    let moved = withAnimation(Motion.standard(reduceMotion: reduceMotion)) {
                        appState.moveDroppedTask(id, to: group, in: modelContext)
                    }
                    if moved { Haptics.tap() }
                } else if let target = handleInsertion(at: value.location) {
                    reorder(id, relativeTo: target.targetID, placement: target.placement, day: day)
                }
            }
    }

    private func handleInsertion(at point: CGPoint) -> TaskListInsertion? {
        guard let (id, frame) = reorderFrames.first(where: { _, frame in
            frame.insetBy(dx: 0, dy: -0.5).contains(point)
        }) else { return nil }
        return TaskListInsertion(targetID: id, placement: point.y < frame.midY ? .before : .after)
    }

    private func reorderPreview(for items: [TodoItem]) -> TaskReorderPreview? {
        guard let draggedRow, let insertion,
              let source = items.firstIndex(where: { $0.persistentModelID == draggedRow.id }),
              let target = items.firstIndex(where: { $0.persistentModelID == insertion.targetID }),
              items[source].isPinned == items[target].isPinned else { return nil }
        return TaskReorderPreview(sourceIndex: source, targetIndex: target, placement: insertion.placement)
    }

    private func clearReorderPreview() {
        insertion = nil
        draggedRow = nil
        appState.taskGroupDropTarget = nil
        appState.liftedTask = nil
    }

    /// 화면에서 이 줄 바로 위에 붙은 할 일 줄. 사이에 구역 제목이 있거나 맨 위 줄이면 nil.
    private static func rowAbove(_ id: PersistentIdentifier?, in sections: [TaskListSection]) -> PersistentIdentifier? {
        guard let id else { return nil }
        var previous: PersistentIdentifier?
        for section in sections {
            if section.title != nil { previous = nil }  // 제목 줄이 끼어 있으면 바로 위 줄이 아니다
            for item in section.items {
                if item.persistentModelID == id { return previous }
                previous = item.persistentModelID
            }
        }
        return nil
    }

    @discardableResult
    private func reorder(_ source: PersistentIdentifier, relativeTo target: PersistentIdentifier,
                         placement: TaskReorder.Placement, day: Date? = nil) -> Bool {
        let moved = withAnimation(Motion.standard(reduceMotion: reduceMotion)) {
            TaskReorder.move(source, relativeTo: target, placement: placement,
                             in: appState.sidebar, upcomingDay: day, rules: appState.rules, context: modelContext)
        }
        if moved { Haptics.tap() }
        return moved
    }

    // 줄 오른쪽 클릭 메뉴. 단축키는 달지 않는다(메뉴 명령·글자 칸과 겹치지 않게).
    @ViewBuilder
    private func rowMenu(_ item: TodoItem, order: [PersistentIdentifier], siblings: [TodoItem]?,
                         day: Date?, edit: @escaping () -> Void) -> some View {
        Button("할 일 편집", action: edit)
        Button(item.isCompleted ? "완료 취소" : "완료") {
            toggleComplete(item, order: order)
        }
        Button("오늘로") {
            withAnimation(Motion.standard(reduceMotion: reduceMotion)) {
                appState.sendToToday(item, in: modelContext)
            }
        }
        Button(item.isPinned ? "고정 해제" : "고정") {
            withAnimation(Motion.standard(reduceMotion: reduceMotion)) {
                appState.togglePin(item, in: modelContext)
            }
        }
        if let siblings {
            let preceding = siblings.prefix(while: { $0 !== item }).last
            let following = siblings.drop(while: { $0 !== item }).dropFirst().first
            Divider()
            Button("위로 이동") {
                if let preceding {
                    reorder(item.persistentModelID, relativeTo: preceding.persistentModelID, placement: .before, day: day)
                }
            }
            .disabled(preceding?.isPinned != item.isPinned)
            Button("아래로 이동") {
                if let following {
                    reorder(item.persistentModelID, relativeTo: following.persistentModelID, placement: .after, day: day)
                }
            }
            .disabled(following?.isPinned != item.isPinned)
        }
        Divider()
        Button("휴지통으로 이동") {
            delete(item, order: order)
        }
    }

    // MARK: - 되돌리기 알림

    private var undoToast: some View {
        // 늘 있는 바깥 ZStack에 animation을 달아야 알림이 사라질 때도 움직임이 적용된다.
        ZStack {
            if let toast = appState.undoToast {
                let serial = appState.undoToastSerial
                // 저장 실패 알림에는 되돌리기 버튼이 없다(onUndo: nil)
                UndoToastView(message: toastMessage(toast), onUndo: toast == .saveFailed ? nil : {
                    withAnimation(Motion.standard(reduceMotion: reduceMotion)) {
                        appState.undo(in: modelContext)
                    }
                })
                // 번호가 바뀌면 다른 뷰로 본다 → 같은 내용이 연달아 떠도 새로 등장하고 타이머도 새로 시작한다.
                .id(serial)
                .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .bottom)))
                // task(id:): 뷰가 보일 때 시작하고 id가 바뀌거나 뷰가 사라지면 취소되는 비동기 작업
                .task(id: serial) {
                    try? await Task.sleep(for: .seconds(5))
                    // 그사이 새 알림이 떴으면(번호가 바뀌었으면) 건드리지 않는다
                    if appState.undoToastSerial == serial {
                        appState.undoToast = nil
                    }
                }
                .padding(.bottom, Metrics.s16)
            }
        }
        // 알림이 뜨고 사라질 때(값 변화)와 같은 알림이 다시 뜰 때(번호 변화) 모두 움직임을 준다.
        .animation(Motion.standard(reduceMotion: reduceMotion), value: appState.undoToast)
        .animation(Motion.standard(reduceMotion: reduceMotion), value: appState.undoToastSerial)
    }

    private func toastMessage(_ toast: AppState.UndoToast) -> String {
        switch toast {
        case .completed: return "완료함"
        case .checklist(_, let checked): return checked ? "하위 할 일 완료함" : "하위 할 일 완료 해제함"
        case .deleted: return "휴지통으로 이동함"
        case .saveFailed: return "저장하지 못했습니다"
        }
    }

    // MARK: - 키·메뉴 동작

    private func openEditor(for id: PersistentIdentifier, revealsRow: Bool = false) {
        appState.detailPopover = nil
        appState.selectedItemID = id
        inlineEditor = InlineTaskEditor(itemID: id, list: appState.sidebar, focusesTitle: true,
                                        revealsRow: revealsRow)
    }

    private func closeEditor(returnFocus: Bool = true) {
        inlineEditor = nil
        appState.detailPopover = nil
        if returnFocus { appState.requestListFocus() }
    }

    /// 새 줄을 선택하고 그 줄이 보이도록 스크롤한다. 목록이 비어 있으면 키를 넘긴다.
    private func moveSelection(to id: PersistentIdentifier?, proxy: ScrollViewProxy) -> KeyPress.Result {
        guard let id else { return .ignored }
        selectedOccurrence = nil
        appState.selectedItemID = id
        withAnimation(Motion.standard(reduceMotion: reduceMotion)) {
            proxy.scrollTo(RowAnchor.item(id))  // anchor 없이: 이미 보이면 그대로, 안 보이면 최소한만 스크롤
        }
        return .handled
    }

    private func selectedItem(in sections: [TaskListSection]) -> TodoItem? {
        guard let id = appState.selectedItemID else { return nil }
        for section in sections {
            if let item = section.items.first(where: { $0.persistentModelID == id }) { return item }
        }
        return nil
    }

    private func toggleComplete(_ item: TodoItem, order: [PersistentIdentifier]) {
        withAnimation(Motion.standard(reduceMotion: reduceMotion)) {
            appState.toggleComplete(item, order: order, in: modelContext)
        }
        if item.isCompleted { Haptics.tap() }  // Space·메뉴로 완료가 된 순간에만
    }

    private func delete(_ item: TodoItem, order: [PersistentIdentifier]) {
        withAnimation(Motion.standard(reduceMotion: reduceMotion)) {
            appState.delete(item, order: order, in: modelContext)
        }
    }

    private var completedTodayCount: Int {
        items.filter { item in
            guard item.deletedAt == nil, let done = item.completedAt else { return false }
            return appState.calendar.isDate(done, inSameDayAs: appState.today)
        }.count
    }

    private func addItem() {
        withAnimation(Motion.standard(reduceMotion: reduceMotion)) {
            _ = appState.makeNewItem(in: modelContext, groups: groups, tags: tags, projects: projects)
        }
    }
}

#Preview {
    @Previewable @State var inlineEditor: InlineTaskEditor?
    let container = PreviewData.makeContainer()
    TaskListView(inlineEditor: $inlineEditor)
        .environment(PreviewData.sampleState(in: container))
        .modelContainer(container)
        .frame(width: 684, height: 800)
}

/// 프리뷰용: 그룹 하나를 열고 제목이 같은 할 일을 선택한 상태
@MainActor
private func groupPreviewState(group name: String, selecting title: String, in container: ModelContainer) -> AppState {
    let state = AppState()
    let context = container.mainContext
    let groups = (try? context.fetch(FetchDescriptor<TodoGroup>())) ?? []
    if let group = groups.first(where: { $0.name == name }) {
        state.sidebar = .group(group.persistentModelID)
    }
    let items = (try? context.fetch(FetchDescriptor<TodoItem>())) ?? []
    state.selectedItemID = items.first { $0.title == title }?.persistentModelID
    return state
}

// 카드 첫 줄이 선택된 상태 (선택 테두리가 위쪽 둥근 모서리를 따라가는지 확인)
#Preview("첫 줄 선택 · 다크") {
    let container = PreviewData.makeContainer()
    TaskListView(inlineEditor: .constant(nil))
        .environment(groupPreviewState(group: "고객사 유지보수", selecting: "고객사A 운영 패치 배포", in: container))
        .modelContainer(container)
        .frame(width: 684, height: 400)
        .preferredColorScheme(.dark)
}

// 카드에 줄이 하나뿐이고 그 줄이 선택된 상태 (네 모서리 모두 둥글게)
#Preview("한 줄 카드 · 다크") {
    let container = PreviewData.makeContainer()
    TaskListView(inlineEditor: .constant(nil))
        .environment(groupPreviewState(group: "신규 프로토타입", selecting: "프로토타입 대시보드 화면 설계", in: container))
        .modelContainer(container)
        .frame(width: 684, height: 300)
        .preferredColorScheme(.dark)
}

#Preview("편집 카드 · 다크") {
    let container = PreviewData.makeContainer()
    let state = groupPreviewState(group: "고객사 유지보수", selecting: "고객사A 운영 패치 배포", in: container)
    let editor = state.selectedItemID.map {
        InlineTaskEditor(itemID: $0, list: state.sidebar, focusesTitle: false, revealsRow: false)
    }
    TaskListView(inlineEditor: .constant(editor))
        .environment(state)
        .modelContainer(container)
        .frame(width: 684, height: 620)
        .preferredColorScheme(.dark)
}

// 마지막 줄 선택 (아래쪽 둥근 모서리가 카드 가장자리와 겹치는지 확인)
#Preview("마지막 줄 선택 · 라이트") {
    let container = PreviewData.makeContainer()
    TaskListView(inlineEditor: .constant(nil))
        .environment(groupPreviewState(group: "고객사 유지보수", selecting: "주간 유지보수 보고서 작성", in: container))
        .modelContainer(container)
        .frame(width: 684, height: 400)
        .preferredColorScheme(.light)
}

// 가운데 줄 선택 (좌우는 카드 테두리 위에, 위아래 구분선은 숨김)
#Preview("가운데 줄 선택 · 라이트") {
    let container = PreviewData.makeContainer()
    TaskListView(inlineEditor: .constant(nil))
        .environment(groupPreviewState(group: "고객사 유지보수", selecting: "로그인 세션 만료 오류 원인 확인", in: container))
        .modelContainer(container)
        .frame(width: 684, height: 400)
        .preferredColorScheme(.light)
}

#Preview("가운데 줄 선택 · 다크") {
    let container = PreviewData.makeContainer()
    TaskListView(inlineEditor: .constant(nil))
        .environment(groupPreviewState(group: "고객사 유지보수", selecting: "로그인 세션 만료 오류 원인 확인", in: container))
        .modelContainer(container)
        .frame(width: 684, height: 400)
        .preferredColorScheme(.dark)
}

// 섹션 제목 바로 아래 첫 줄 선택 (오늘 목록: 고정됨 제목 아래 첫 줄)
#Preview("섹션 제목 아래 첫 줄 · 다크") {
    let container = PreviewData.makeContainer()
    TaskListView(inlineEditor: .constant(nil))
        .environment(PreviewData.sampleState(in: container))
        .modelContainer(container)
        .frame(width: 684, height: 600)
        .preferredColorScheme(.dark)
}
