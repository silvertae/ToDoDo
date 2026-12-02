import SwiftUI
import SwiftData

/// 그룹 표시(색 점 + 이름). 누르면 그룹을 고르는 메뉴가 열린다.
struct GroupPickerButton: View {
    @Binding var group: TodoGroup?
    let groups: [TodoGroup]

    var body: some View {
        // Menu: 누르면 항목 목록이 펼쳐지는 버튼
        Menu {
            Button {
                group = nil
            } label: {
                Text(group == nil ? "✓ 미분류" : "미분류")
            }
            ForEach(groups) { candidate in
                Button {
                    group = candidate
                } label: {
                    // 메뉴 항목은 시스템이 그려서 색 점 대신 체크로 현재 선택을 표시
                    Text(group === candidate ? "✓ \(candidate.name)" : candidate.name)
                }
            }
        } label: {
            HStack(spacing: Metrics.s8) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(group?.color.color ?? Theme.off)
                    .frame(width: 8, height: 8)
                Text(group?.name ?? "미분류")
                    .font(Typography.caption)
                    .foregroundStyle(Theme.subtle)
            }
            .contentShape(Rectangle())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .accessibilityLabel("그룹 바꾸기")
    }
}

private struct GroupPickerPreview: View {
    @Query(sort: \TodoGroup.order) private var groups: [TodoGroup]
    @State private var selected: TodoGroup?
    var body: some View {
        GroupPickerButton(group: $selected, groups: groups)
    }
}

#Preview {
    GroupPickerPreview()
        .modelContainer(PreviewData.makeContainer())
        .padding()
        .background(Theme.panel)
        .preferredColorScheme(.dark)
}
