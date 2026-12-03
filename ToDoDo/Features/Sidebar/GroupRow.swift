import SwiftUI
import SwiftData

/// 사이드바의 그룹 한 줄: 색 점(누르면 색 고르기) · 이름(더블클릭으로 그 자리 편집) · 미완료 개수.
struct GroupRow: View {
    // @Bindable: @Model 객체의 속성을 $group.name처럼 바인딩으로 쓸 수 있게 한다.
    @Bindable var group: TodoGroup
    let count: Int
    let isSelected: Bool
    /// 끌어다 놓을 자리로 표시 중인지. 그때는 라벤더 테두리가 위에 그려지므로 회색 테두리를 뺀다.
    var isDropTarget = false
    /// 이름 편집 중인지. 사이드바가 "어느 그룹을 편집 중인지" 하나만 기억한다.
    @Binding var isEditing: Bool
    let onSelect: () -> Void
    let onDelete: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showsPalette = false
    @State private var draft = ""
    // @FocusState: 입력창에 커서가 있는지. true로 바꾸면 커서가 들어간다.
    @FocusState private var nameFocused: Bool

    var body: some View {
        HStack(spacing: Metrics.s8) {
            // 색 점은 팔레트만 연다 (줄 선택 제스처는 오른쪽 이름 영역에만 붙인다)
            colorButton
                .padding(.vertical, Metrics.s4)
            if isEditing {
                // 편집 중에는 끌기·탭 제스처를 붙이지 않아 입력창 안 글자 선택이 그대로 된다.
                HStack(spacing: Metrics.s8) {
                    nameField
                    countText
                }
                .padding(.vertical, Metrics.s4)
                .padding(.trailing, Metrics.s8)
            } else {
                HStack(spacing: Metrics.s8) {
                    Text(group.name)
                        .font(isSelected ? Typography.sidebarItemSelected : Typography.sidebarItem)
                        .foregroundStyle(isSelected ? Theme.ink : Theme.muted)
                        .lineLimit(1)
                    Spacer(minLength: Metrics.s4)
                    countText
                }
                .padding(.vertical, Metrics.s4)
                .padding(.trailing, Metrics.s8)
                .contentShape(Rectangle())  // 빈 곳을 눌러도 반응하게
                // 더블클릭 → 이름 편집. 한 번 클릭(선택)은 함께(simultaneous) 처리해서 기다림 없이 바로 선택된다.
                .onTapGesture(count: 2) { startEditing() }
                .simultaneousGesture(TapGesture().onEnded { onSelect() })
                // .draggable: 이 줄을 끌 수 있게 한다. 끄는 동안 건네는 값은 그룹 식별자 문자열.
                .draggable(GroupDrag.payload(for: group)) { dragPreview }
            }
        }
        .padding(.leading, Metrics.s4)
        .background(isSelected ? Theme.sel : Color.clear,
                    in: RoundedRectangle(cornerRadius: Metrics.radiusSidebarItem))
        .overlay {
            if isSelected && !isDropTarget {
                RoundedRectangle(cornerRadius: Metrics.radiusSidebarItem).strokeBorder(Theme.line)
            }
        }
        // 편집이 끝나면(↩, 포커스 해제, 다른 그룹 편집·선택 등 어떤 이유든) 입력한 이름을 확정한다.
        .onChange(of: isEditing) { wasEditing, editing in
            if wasEditing && !editing { applyDraft() }
        }
        // .contextMenu: 우클릭하면 뜨는 메뉴
        .contextMenu {
            Button("이름 변경") { startEditing() }
            Button("그룹 삭제", role: .destructive) { onDelete() }
        }
        .accessibilityAddTraits(.isButton)
    }

    private var countText: some View {
        Text("\(count)")
            .font(Typography.caption)
            .foregroundStyle(Theme.subtle)
            // 숫자가 굴러가며 바뀐다 (animation 안에서만 동작)
            .contentTransition(.numericText())
            .animation(Motion.standard(reduceMotion: reduceMotion), value: count)
    }

    // 끄는 동안 마우스 옆에 보이는 모양
    private var dragPreview: some View {
        HStack(spacing: Metrics.s8) {
            RoundedRectangle(cornerRadius: 3)
                .fill(group.color.color)
                .frame(width: 10, height: 10)
            Text(group.name)
                .font(Typography.sidebarItem)
                .foregroundStyle(Theme.ink)
        }
        .padding(Metrics.s8)
        .background(Theme.sel, in: RoundedRectangle(cornerRadius: Metrics.radiusSidebarItem))
    }

    // 색 점. 누르면 팔레트 팝오버가 점 아래에 뜬다.
    private var colorButton: some View {
        Button {
            showsPalette = true
        } label: {
            RoundedRectangle(cornerRadius: 3)
                .fill(group.color.color)
                .frame(width: 10, height: 10)
                .overlay {
                    // 팔레트가 열려 있는 동안 점 둘레에 강조 테두리
                    if showsPalette {
                        RoundedRectangle(cornerRadius: 4)
                            .strokeBorder(Theme.focusRing, lineWidth: 2)
                            .padding(-2)
                    }
                }
                .frame(width: 20, height: 20)  // 누르기 쉬운 크기
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("색 변경")
        .accessibilityLabel("\(group.name) 색상 변경")
        // .popover: 버튼 옆에 작은 말풍선 창을 띄운다. isPresented가 false가 되면 닫힌다.
        .popover(isPresented: $showsPalette, arrowEdge: .bottom) {
            GroupColorPalette(color: colorBinding)
        }
    }

    // 색을 바꾸면 바로 저장한다. 모델 값이라 목록·상세의 색 점도 함께 바뀐다.
    private var colorBinding: Binding<GroupColor> {
        Binding(
            get: { group.color },
            set: { newValue in
                group.color = newValue
                save()
            }
        )
    }

    private var nameField: some View {
        TextField("그룹 이름", text: $draft)
            .textFieldStyle(.plain)
            .font(Typography.sidebarItemSelected)
            .foregroundStyle(Theme.ink)
            .focused($nameFocused)
            .onSubmit { isEditing = false }  // ↩ 누르면 편집 끝 → onChange(of: isEditing)에서 확정
            // 커서가 빠져나가면(다른 곳 클릭) 편집 끝
            .onChange(of: nameFocused) { _, focused in
                if !focused { isEditing = false }
            }
            // .task: 뷰가 나타난 직후 한 번 실행. 지금 이름을 채우고 커서를 넣는다.
            .task {
                draft = group.name
                nameFocused = true
            }
    }

    private func startEditing() {
        isEditing = true
    }

    /// 입력한 이름을 확정한다. 편집이 끝날 때 한 번만 불린다.
    private func applyDraft() {
        // 그룹이 이미 지워졌으면(삭제와 편집 종료가 겹친 경우) 건드리지 않는다.
        guard group.modelContext != nil, !group.isDeleted else { return }
        GroupEditing.rename(group, to: draft)  // 빈 이름이면 원래 이름 유지
        draft = ""  // 다음 편집에 지난 입력이 남지 않게
        save()
    }

    private func save() {
        do {
            try modelContext.save()
        } catch {
            assertionFailure("저장 실패: \(error)")
        }
    }
}

#Preview {
    @Previewable @State var editing = false
    let container = PreviewData.makeContainer()
    let group = (try? container.mainContext.fetch(FetchDescriptor<TodoGroup>(sortBy: [SortDescriptor(\.order)])))?.first
    VStack(spacing: 0) {
        if let group {
            GroupRow(group: group, count: 3, isSelected: true, isEditing: $editing,
                     onSelect: {}, onDelete: {})
            GroupRow(group: group, count: 3, isSelected: false, isEditing: .constant(false),
                     onSelect: {}, onDelete: {})
        }
    }
    .padding(Metrics.s8)
    .frame(width: Metrics.sidebarWidth)
    .background(Theme.side)
    .modelContainer(container)
    .preferredColorScheme(.dark)
}

/// 그룹 끌어다 놓기에서 주고받는 문자열. 영구 식별자를 JSON으로 바꿔 담는다.
enum GroupDrag {
    private static let prefix = "todo-group:"

    static func payload(for group: TodoGroup) -> String {
        guard let data = try? JSONEncoder().encode(group.persistentModelID),
              let json = String(data: data, encoding: .utf8)
        else { return "" }
        return prefix + json
    }

    /// 문자열을 다시 식별자로 푼다. 우리 앱의 그룹 끌기가 아니면 nil.
    static func id(from payload: String) -> PersistentIdentifier? {
        guard payload.hasPrefix(prefix) else { return nil }
        let data = Data(payload.dropFirst(prefix.count).utf8)
        return try? JSONDecoder().decode(PersistentIdentifier.self, from: data)
    }
}
