import SwiftUI
import SwiftData

/// 그룹 표시(색 점 + 이름). 누르면 그룹을 고르는 팝오버가 열린다.
/// isPresented는 바깥(상세 패널)이 쥐고 있어서 ⌘⇧M 메뉴로도 열 수 있다.
struct GroupPickerButton: View {
    @Binding var group: TodoGroup?
    let groups: [TodoGroup]
    @Binding var isPresented: Bool
    /// 팝오버를 직접 닫았을 때(고르기·Esc) 불린다. 바깥을 눌러 닫힌 경우에는 불리지 않는다.
    var onDone: () -> Void = {}

    var body: some View {
        Button {
            isPresented = true
        } label: {
            HStack(spacing: Metrics.s8) {
                GroupDot(group: group)
                Text(group?.name ?? "미분류")
                    .font(Typography.caption)
                    .foregroundStyle(Theme.subtle)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .fixedSize()
        .accessibilityLabel("그룹 바꾸기")
        // .popover: 버튼 옆에 떠 있는 작은 창. 바깥을 누르면 시스템이 isPresented를 false로 바꾼다.
        .popover(isPresented: $isPresented, arrowEdge: .bottom) {
            GroupChoiceContent(
                current: group,
                groups: groups,
                onPick: { picked in
                    group = picked  // 저장은 상세 패널의 onChange(of: item.group)가 한다
                    isPresented = false
                    onDone()
                },
                onCancel: {
                    isPresented = false
                    onDone()
                }
            )
        }
    }
}

/// 그룹 색 점. 미분류(nil)는 꺼진 색.
private struct GroupDot: View {
    let group: TodoGroup?

    var body: some View {
        RoundedRectangle(cornerRadius: 2)
            .fill(group?.color.color ?? Theme.off)
            .frame(width: 8, height: 8)
    }
}

/// 팝오버 안쪽: "미분류"와 그룹 목록. ↑↓로 옮기고 ↩로 고르며, Esc로 닫는다. 눌러서 골라도 된다.
struct GroupChoiceContent: View {
    let current: TodoGroup?
    let groups: [TodoGroup]
    let onPick: (TodoGroup?) -> Void
    let onCancel: () -> Void

    /// 키보드로 옮겨 다니는 줄 번호 (0 = 미분류)
    @State private var highlighted = 0
    // @FocusState: 팝오버가 열리면 키 입력을 받도록 포커스를 가져온다.
    @FocusState private var focused: Bool

    /// 고를 수 있는 값: 맨 앞 nil(미분류) + 그룹들
    private var options: [TodoGroup?] { [nil] + groups }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // indices: 0, 1, 2 … 번호로 돌린다 (nil이 섞여 있어 번호를 식별자로 쓴다)
            ForEach(options.indices, id: \.self) { index in
                row(index)
            }
        }
        .padding(Metrics.s4)
        .frame(width: 200)
        .background(Theme.pop)
        .overlay(RoundedRectangle(cornerRadius: Metrics.radiusCard).strokeBorder(Theme.line))
        .clipShape(RoundedRectangle(cornerRadius: Metrics.radiusCard))
        // 팝오버 그림자 (시안 값 0 8 24, 검정 25%)
        .shadow(color: .black.opacity(0.25), radius: 12, y: 8)
        // .focusable(): 버튼이 아닌 뷰도 키보드 포커스를 받을 수 있게 한다. 포커스 테두리는 끈다.
        .focusable()
        .focusEffectDisabled()
        .focused($focused)
        // .defaultFocus: 이 화면(팝오버 창)이 처음 포커스를 정할 때 여기로 오게 한다.
        .defaultFocus($focused, true)
        .onAppear {
            // ===: 같은 객체인지 비교 (nil끼리도 같다고 본다)
            highlighted = options.firstIndex(where: { $0 === current }) ?? 0
            // onAppear는 팝오버 창이 키 입력을 받을 준비(key window)가 되기 전에 불릴 수 있다.
            // 그때 포커스를 주면 무시되므로, 다음 차례(메인 스레드의 다음 실행)에 한 번 더 준다.
            focused = true
            Task { @MainActor in focused = true }
        }
        // .onKeyPress: 포커스가 있을 때 특정 키를 받는다. .handled를 돌려주면 시스템 기본 동작(삑 소리 등)을 막는다.
        .onKeyPress(.upArrow) {
            highlighted = max(highlighted - 1, 0)
            return .handled
        }
        .onKeyPress(.downArrow) {
            highlighted = min(highlighted + 1, options.count - 1)
            return .handled
        }
        .onKeyPress(.return) {
            // 그룹 목록이 바뀌어 번호가 범위를 벗어났으면 아무것도 하지 않는다
            guard options.indices.contains(highlighted) else { return .ignored }
            onPick(options[highlighted])
            return .handled
        }
        // .onExitCommand: macOS에서 Esc를 눌렀을 때 불린다.
        .onExitCommand(perform: onCancel)
    }

    private func row(_ index: Int) -> some View {
        let option = options[index]
        let isCurrent = option === current
        return Button {
            onPick(option)
        } label: {
            HStack(spacing: Metrics.s8) {
                GroupDot(group: option)
                Text(option?.name ?? "미분류")
                    .font(Typography.sidebarItem)
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, Metrics.s8)
            .padding(.vertical, Metrics.s8)
            // 지금 그룹: 사이드바 선택 항목과 같은 모양 (다크에서 sel이 pop과 같아 얇은 테두리로 구분)
            .background(isCurrent ? Theme.sel : Color.clear,
                        in: RoundedRectangle(cornerRadius: Metrics.radiusSidebarItem))
            .overlay {
                // 키보드 위치 테두리가 같은 줄에 그려질 때는 회색 테두리를 빼 반투명 라벤더 밑에 회색이 비치지 않게 한다.
                if isCurrent && index != highlighted {
                    RoundedRectangle(cornerRadius: Metrics.radiusSidebarItem).strokeBorder(Theme.line)
                }
            }
            // 키보드 위치: 목록의 선택 줄과 같은 안쪽 2px 테두리
            .overlay {
                if index == highlighted {
                    RoundedRectangle(cornerRadius: Metrics.radiusSidebarItem)
                        .strokeBorder(Theme.focusRing, lineWidth: 2)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct GroupPickerPreview: View {
    @Query(sort: \TodoGroup.order) private var groups: [TodoGroup]
    @State private var selected: TodoGroup?
    @State private var isPresented = false
    var body: some View {
        GroupPickerButton(group: $selected, groups: groups, isPresented: $isPresented)
    }
}

private struct GroupChoicePreview: View {
    @Query(sort: \TodoGroup.order) private var groups: [TodoGroup]
    var body: some View {
        GroupChoiceContent(current: groups.first, groups: groups, onPick: { _ in }, onCancel: {})
    }
}

#Preview {
    GroupPickerPreview()
        .modelContainer(PreviewData.makeContainer())
        .padding()
        .background(Theme.panel)
        .preferredColorScheme(.dark)
}

#Preview("그룹 팝오버 다크") {
    GroupChoicePreview()
        .modelContainer(PreviewData.makeContainer())
        .padding(Metrics.s24)
        .background(Theme.panel)
        .preferredColorScheme(.dark)
}

#Preview("그룹 팝오버 라이트") {
    GroupChoicePreview()
        .modelContainer(PreviewData.makeContainer())
        .padding(Metrics.s24)
        .background(Theme.panel)
        .preferredColorScheme(.light)
}
