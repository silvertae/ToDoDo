import SwiftUI
import SwiftData

struct ProjectEditor: View {
    let project: TodoProject?
    let onSave: (TodoProject) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(AppState.self) private var appState
    @Query(sort: \TodoGroup.order) private var groups: [TodoGroup]
    @State private var name: String
    @State private var groupID: PersistentIdentifier?
    @State private var saveFailed = false
    @FocusState private var nameFocused: Bool

    init(project: TodoProject?, initialGroup: TodoGroup?, onSave: @escaping (TodoProject) -> Void) {
        self.project = project
        self.onSave = onSave
        _name = State(initialValue: project?.name ?? "")
        _groupID = State(initialValue: initialGroup?.persistentModelID)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Metrics.s16) {
            Text(project == nil ? "새 프로젝트" : "프로젝트 편집")
                .font(Typography.detailTitle)
                .foregroundStyle(Theme.ink)
            TextField("프로젝트 이름", text: $name)
                .focused($nameFocused)
                .defaultFocus($nameFocused, true)
            Picker("그룹", selection: $groupID) {
                Text("그룹 없음").tag(nil as PersistentIdentifier?)
                ForEach(groups) { group in
                    Text(group.name).tag(group.persistentModelID as PersistentIdentifier?)
                }
            }
            if saveFailed {
                Text("프로젝트를 저장하지 못했습니다.")
                    .font(Typography.caption)
                    .foregroundStyle(Theme.muted)
            }
            HStack(spacing: Metrics.s8) {
                Spacer()
                Button("취소") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("저장", action: save)
                    .keyboardShortcut(.defaultAction)
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(Metrics.s24)
        .frame(width: 340)
        .background(Theme.panel)
    }

    private func save() {
        let group = groups.first { $0.persistentModelID == groupID }
        guard let saved = ProjectEditing.save(project, name: name, group: group, in: modelContext,
                                                commit: appState.commit) else {
            saveFailed = true
            return
        }
        onSave(saved)
        dismiss()
    }
}
