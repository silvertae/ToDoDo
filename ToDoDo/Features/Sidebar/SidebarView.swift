import SwiftUI
import SwiftData

/// 왼쪽 사이드바: 검색 자리 → 자동 목록 → 그룹 → 미분류 → 태그 → 외관 전환.
struct SidebarView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("appearance") private var appearance: AppearanceMode = .system
    // @Query: 저장소에서 모델을 읽어 오고, 바뀌면 화면을 자동으로 다시 그린다.
    @Query private var items: [TodoItem]
    @Query(sort: \TodoGroup.order) private var groups: [TodoGroup]
    @Query(sort: \TodoProject.name) private var projects: [TodoProject]
    @Query(sort: \TodoTag.name) private var tags: [TodoTag]
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// 이름 편집 중인 그룹 (한 번에 하나)
    @State private var editingGroupID: PersistentIdentifier?
    /// 삭제 확인 창에 띄울 내용 (nil이면 창 닫힘). 모델 대신 값만 담아, 지운 뒤에 다시 읽혀도 안전하다.
    @State private var pendingDelete: PendingGroupDelete?
    @State private var projectEditor: ProjectEditorSession?
    @State private var pendingProjectDelete: TodoProject?
    /// 끌어다 놓기 중 위에 올라와 있는 그룹 줄
    @State private var dropTargetID: PersistentIdentifier?

    var body: some View {
        let rules = appState.rules  // 줄마다 새로 만들지 않도록 한 번만
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Button {
                        appState.isSearchPresented = true
                    } label: {
                        searchField
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("검색")
                    .padding(.bottom, Metrics.s12)

                    ForEach(SmartList.allCases) { list in
                        SidebarRow(
                            title: list.title,
                            count: list == .logbook ? nil : rules.count(for: list, from: items),
                            isSelected: appState.sidebar == .smart(list)
                        ) { selected in
                            Image(systemName: list.symbol)
                                .font(.system(size: 13))
                                .foregroundStyle(selected ? Theme.accent : Theme.subtle)
                        } action: {
                            appState.sidebar = .smart(list)
                        }
                    }

                    // 그룹이 없어도 "+ 새 그룹"을 누를 수 있게 섹션은 항상 보인다.
                    sectionLabel("그룹 · 점을 눌러 색 변경")
                    ForEach(groups) { group in
                        groupRow(group, count: rules.count(in: group, from: items))
                        ForEach(projects.filter { $0.group === group }) { project in
                            projectRow(project, rules: rules)
                                .padding(.leading, Metrics.s16)
                        }
                    }
                    newGroupButton

                    sectionLabel("프로젝트")
                    ForEach(projects.filter { $0.group == nil }) { project in
                        projectRow(project, rules: rules)
                    }
                    newProjectButton

                    // 미분류: 미완료 할 일이 있을 때만
                    let unclassified = rules.count(in: nil, from: items)
                    if unclassified > 0 {
                        SidebarRow(title: "미분류", count: unclassified,
                                   isSelected: appState.sidebar == .unclassified) { _ in
                            colorDot(Theme.off)
                        } action: {
                            appState.sidebar = .unclassified
                        }
                    }

                    if !tags.isEmpty {
                        sectionLabel("태그")
                        ForEach(tags) { tag in
                            SidebarRow(title: "#\(tag.name)", count: nil,
                                       isSelected: appState.sidebar == .tag(tag.persistentModelID)) { _ in
                                EmptyView()
                            } action: {
                                appState.sidebar = .tag(tag.persistentModelID)
                            }
                        }
                    }
                }
                .padding(.horizontal, Metrics.s8)
                .padding(.top, Metrics.s12)
            }
            .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) {
                appState.sidebarDropBounds = $0
            }
            .onDisappear {
                appState.sidebarDropBounds = .null
                appState.sidebarGroupFrames.removeAll()
            }
            appearanceSwitch
                .padding(Metrics.s8)
        }
        .background(Theme.side)
        // 다른 줄을 고르면 이름 편집을 끝낸다(확정은 GroupRow가 한다). 새로 만든 그룹처럼
        // 고른 그룹이 바로 편집 중인 그룹이면 그대로 둔다.
        .onChange(of: appState.sidebar) { _, selection in
            if let editing = editingGroupID, selection != .group(editing) {
                editingGroupID = nil
            }
        }
        // .confirmationDialog: 확인 창. presenting에 넘긴 값이 있을 때만 버튼 클로저가 그 값을 받는다.
        .confirmationDialog(
            pendingDelete.map { "‘\($0.name)’ 그룹을 삭제할까요?" } ?? "",
            isPresented: Binding(
                get: { pendingDelete != nil },
                set: { if !$0 { pendingDelete = nil } }
            ),
            titleVisibility: .visible,
            presenting: pendingDelete
        ) { pending in
            Button("삭제", role: .destructive) { delete(pending) }
            Button("취소", role: .cancel) {}
        } message: { pending in
            if pending.itemCount > 0 {
                Text("할 일 \(pending.itemCount)개는 미분류로 옮겨집니다.")
            }
            if pending.projectCount > 0 {
                Text("프로젝트 \(pending.projectCount)개는 독립 프로젝트로 남습니다.")
            }
        }
        .sheet(item: $projectEditor) { session in
            ProjectEditor(project: session.project, initialGroup: session.group) { project in
                appState.sidebar = .project(project.persistentModelID)
            }
        }
        .alert(
            pendingProjectDelete.map { "‘\($0.name)’ 프로젝트를 삭제할까요?" } ?? "",
            isPresented: Binding(
                get: { pendingProjectDelete != nil },
                set: { if !$0 { pendingProjectDelete = nil } }
            ),
            presenting: pendingProjectDelete
        ) { project in
            Button("삭제", role: .destructive) { deleteProject(project) }
            Button("취소", role: .cancel) {}
        } message: { project in
            Text(project.group.map { "할 일은 ‘\($0.name)’ 그룹에 남습니다." } ?? "할 일은 미분류로 옮겨집니다.")
        }
    }

    // MARK: - 그룹

    private func groupRow(_ group: TodoGroup, count: Int) -> some View {
        let id = group.persistentModelID
        return GroupRow(
            group: group,
            count: count,
            isSelected: appState.sidebar == .group(id),
            isDropTarget: dropTargetID == id,
            // "이 그룹이 편집 중인가"를 Bool 바인딩으로 바꿔 넘긴다.
            isEditing: Binding(
                get: { editingGroupID == id },
                set: { editing in
                    if editing {
                        editingGroupID = id
                    } else if editingGroupID == id {
                        // 다른 그룹이 이미 편집을 시작했으면 그 편집은 건드리지 않는다.
                        editingGroupID = nil
                    }
                }
            ),
            onSelect: { appState.sidebar = .group(id) },
            onDelete: {
                pendingDelete = PendingGroupDelete(
                    id: id,
                    name: group.name,
                    itemCount: group.items?.filter { $0.deletedAt == nil && $0.project == nil }.count ?? 0,
                    projectCount: group.projects?.count ?? 0
                )
            }
        )
        .overlay {
            // 끌어다 놓을 자리 표시
            if dropTargetID == id || appState.taskGroupDropTarget == id {
                RoundedRectangle(cornerRadius: Metrics.radiusSidebarItem)
                    .strokeBorder(Theme.focusRing, lineWidth: 2)
            }
        }
        .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) {
            appState.sidebarGroupFrames[id] = $0
        }
        .onDisappear {
            appState.sidebarGroupFrames[id] = nil
        }
        // 끌기(.draggable)는 GroupRow 안에서 붙인다 (이름 편집 중에는 끄기 위해).
        // .dropDestination: 다른 그룹 줄을 이 줄 위에 놓으면 그 자리로 옮기고,
        // 할 일 줄을 놓으면 그 할 일을 이 그룹으로 옮긴다.
        .dropDestination(for: String.self) { payloads, _ in
            guard let payload = payloads.first else { return false }
            if ItemDrag.id(from: payload) != nil {
                return moveItem(payload: payload, onto: group)
            }
            return moveGroup(payload: payload, onto: group)
        } isTargeted: { targeted in
            if targeted {
                dropTargetID = id
            } else if dropTargetID == id {
                dropTargetID = nil
            }
        }
    }

    // "+ 새 그룹": 만들고 → 저장 → 선택 → 이름 편집 상태로 연다.
    private var newGroupButton: some View {
        Button {
            withAnimation(Motion.standard(reduceMotion: reduceMotion)) {
                let group = GroupEditing.makeGroup(existing: groups, in: modelContext)
                // 저장 전 ID는 임시값이라 저장 후 바뀐다. 먼저 저장해 영구 ID로 선택한다.
                save()
                appState.sidebar = .group(group.persistentModelID)
                editingGroupID = group.persistentModelID
            }
        } label: {
            Text("+ 새 그룹")
                .font(Typography.caption)
                .foregroundStyle(Theme.subtle)
                .padding(.horizontal, Metrics.s8)
                .padding(.vertical, Metrics.s8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// 확인을 누른 순간에만 식별자로 실제 그룹을 찾아 지운다.
    private func delete(_ pending: PendingGroupDelete) {
        pendingDelete = nil
        guard let group = groups.first(where: { $0.persistentModelID == pending.id }) else { return }
        if editingGroupID == pending.id {
            editingGroupID = nil
        }
        withAnimation(Motion.standard(reduceMotion: reduceMotion)) {
            appState.deleteGroup(group, in: modelContext)
        }
    }

    /// 끌어 온 그룹을 target 자리로 옮긴다. target보다 아래로 옮기면 target 뒤, 위로 옮기면 target 앞.
    private func moveGroup(payload: String, onto target: TodoGroup) -> Bool {
        dropTargetID = nil
        guard let draggedID = GroupDrag.id(from: payload),
              let from = groups.firstIndex(where: { $0.persistentModelID == draggedID }),
              let to = groups.firstIndex(where: { $0.persistentModelID == target.persistentModelID }),
              from != to
        else { return false }
        withAnimation(Motion.standard(reduceMotion: reduceMotion)) {
            // Array.move 규칙: toOffset은 "옮기기 전 배열에서 끼워 넣을 위치"
            Reorder.move(groups, fromOffsets: IndexSet(integer: from), toOffset: to > from ? to + 1 : to)
        }
        save()
        Haptics.tap()  // 순서가 바뀐 순간
        return true
    }

    /// 끌어 온 할 일을 target 그룹으로 옮긴다. 정렬 순서·선택은 그대로. 이미 그 그룹이면 false.
    private func moveItem(payload: String, onto target: TodoGroup) -> Bool {
        dropTargetID = nil
        guard let itemID = ItemDrag.id(from: payload) else { return false }
        let moved = withAnimation(Motion.standard(reduceMotion: reduceMotion)) {
            appState.moveDroppedTask(itemID, to: target.persistentModelID, in: modelContext)
        }
        guard moved else { return false }
        Haptics.tap()
        return true
    }

    /// 실패하면 Persistence가 알림을 보내 메인 창에 "저장하지 못했습니다" 토스트가 뜬다.
    private func save() {
        Persistence.save(modelContext)
    }

    private var newProjectButton: some View {
        Button {
            let group: TodoGroup?
            if case .group(let id) = appState.sidebar {
                group = groups.first { $0.persistentModelID == id }
            } else {
                group = nil
            }
            projectEditor = ProjectEditorSession(group: group)
        } label: {
            Text("+ 새 프로젝트")
                .font(Typography.caption)
                .foregroundStyle(Theme.subtle)
                .padding(Metrics.s8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func projectRow(_ project: TodoProject, rules: ListRules) -> some View {
        let selection = SidebarSelection.project(project.persistentModelID)
        return SidebarRow(
            title: project.name,
            count: rules.count(inProject: project.persistentModelID, from: items),
            isSelected: appState.sidebar == selection
        ) { selected in
            Image(systemName: "folder")
                .font(.system(size: 12))
                .foregroundStyle(selected ? Theme.accent : Theme.subtle)
                .frame(width: 14)
        } action: {
            appState.sidebar = selection
        }
        .contextMenu {
            Button("프로젝트 편집") { projectEditor = ProjectEditorSession(project: project, group: project.group) }
            Button("프로젝트 삭제", role: .destructive) { pendingProjectDelete = project }
        }
    }

    private func deleteProject(_ project: TodoProject) {
        let id = project.persistentModelID
        let fallback = project.group.map { SidebarSelection.group($0.persistentModelID) } ?? .unclassified
        pendingProjectDelete = nil
        guard ProjectEditing.delete(project, in: modelContext, commit: appState.commit) else { return }
        if appState.sidebar == .project(id) {
            appState.sidebar = fallback
        }
    }

    // MARK: - 공통 모양

    // 검색 자리 (누르면 ⌘K 검색 창이 열린다)
    private var searchField: some View {
        HStack(spacing: Metrics.s8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 12))
                .foregroundStyle(Theme.subtle)
            Text("검색")
                .font(Typography.sidebarItem)
                .foregroundStyle(Theme.subtle)
            Spacer()
            Text("⌘K")
                .font(Typography.mono)
                .foregroundStyle(Theme.subtle)
        }
        .padding(.horizontal, Metrics.s12)
        .padding(.vertical, Metrics.s8)
        .background(Theme.raise, in: RoundedRectangle(cornerRadius: Metrics.radiusControl))
        .overlay(RoundedRectangle(cornerRadius: Metrics.radiusControl).strokeBorder(Theme.line))
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(Typography.caption.weight(.medium))
            .tracking(Typography.sectionLabelTracking)
            .foregroundStyle(Theme.subtle)
            .padding(.horizontal, Metrics.s12)
            .padding(.top, Metrics.s16)
            .padding(.bottom, Metrics.s4)
    }

    private func colorDot(_ color: Color) -> some View {
        RoundedRectangle(cornerRadius: 3)
            .fill(color)
            .frame(width: 10, height: 10)
            .frame(width: 14)
    }

    // 하단 라이트/다크 세그먼트. 지금 보이는 모드 쪽이 켜져 보인다.
    private var appearanceSwitch: some View {
        HStack(spacing: Metrics.s4) {
            appearanceButton(.light, title: "라이트", symbol: "sun.max")
            appearanceButton(.dark, title: "다크", symbol: "moon")
        }
        // 켜진 배경은 버튼 뒤에 한 장만 깔고, 좌우 위치만 움직인다.
        .background { appearanceHighlight }
        .padding(Metrics.s4)
        .background(Theme.raise, in: RoundedRectangle(cornerRadius: Metrics.radiusControl))
        .overlay(RoundedRectangle(cornerRadius: Metrics.radiusControl).strokeBorder(Theme.line))
    }

    // 켜진 쪽(라이트/다크)을 보여주는 배경. 위치(offset)만 애니메이션하므로 색이나 아이콘은 움직이지 않는다.
    private var appearanceHighlight: some View {
        // GeometryReader: 부모가 정해준 크기를 읽는다. 절반 너비(간격 제외)를 계산하려고 쓴다.
        GeometryReader { proxy in
            let half = (proxy.size.width - Metrics.s4) / 2
            let isLight = colorScheme == .light
            RoundedRectangle(cornerRadius: Metrics.radiusSidebarItem)
                .fill(Theme.card)
                .frame(width: max(half, 0))
                // animation(_:body:): body 안(위치)의 변화만 애니메이션한다. 첫 렌더에는 변화가 없어 애니메이션도 없다.
                .animation(Motion.standard(reduceMotion: reduceMotion)) { content in
                    content.offset(x: isLight ? 0 : half + Metrics.s4)
                }
        }
    }

    private func appearanceButton(_ mode: AppearanceMode, title: String, symbol: String) -> some View {
        let isOn = mode.colorScheme == colorScheme
        return Button {
            appearance = mode
        } label: {
            HStack(spacing: Metrics.s8) {
                Image(systemName: symbol)
                Text(title)
            }
            .font(Typography.caption)
            .foregroundStyle(isOn ? Theme.ink : Theme.subtle)
            .frame(maxWidth: .infinity)
            .padding(.vertical, Metrics.s8)
            .contentShape(Rectangle())  // 빈 곳을 눌러도 버튼이 반응하게
        }
        .buttonStyle(.plain)
    }
}

/// 삭제 확인 창에 넘기는 값. 모델(TodoGroup)을 들고 있지 않는다.
private struct PendingGroupDelete {
    let id: PersistentIdentifier
    let name: String
    let itemCount: Int
    let projectCount: Int
}

private struct ProjectEditorSession: Identifiable {
    let id = UUID()
    var project: TodoProject?
    var group: TodoGroup?
}

/// 사이드바 한 줄. leading: 앞쪽 아이콘을 만드는 클로저(선택 여부를 받는다).
private struct SidebarRow<Leading: View>: View {
    let title: String
    let count: Int?
    let isSelected: Bool
    // @ViewBuilder: 클로저 안에서 if 등으로 뷰를 조립할 수 있게 한다.
    @ViewBuilder let leading: (Bool) -> Leading
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) {
            HStack(spacing: Metrics.s8) {
                leading(isSelected)
                Text(title)
                    .font(isSelected ? Typography.sidebarItemSelected : Typography.sidebarItem)
                    .foregroundStyle(isSelected ? Theme.ink : Theme.muted)
                    .lineLimit(1)
                Spacer(minLength: Metrics.s4)
                if let count {
                    Text("\(count)")
                        .font(Typography.caption)
                        .foregroundStyle(Theme.subtle)
                        // 숫자가 굴러가며 바뀐다 (animation 안에서만 동작)
                        .contentTransition(.numericText())
                        .animation(Motion.standard(reduceMotion: reduceMotion), value: count)
                }
            }
            .padding(.horizontal, Metrics.s8)
            .padding(.vertical, Metrics.s8)
            .background(isSelected ? Theme.sel : Color.clear,
                        in: RoundedRectangle(cornerRadius: Metrics.radiusSidebarItem))
            .overlay {
                if isSelected {
                    RoundedRectangle(cornerRadius: Metrics.radiusSidebarItem).strokeBorder(Theme.line)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    SidebarView()
        .environment(AppState())
        .modelContainer(PreviewData.makeContainer())
        .frame(width: Metrics.sidebarWidth, height: 700)
}
