import SwiftUI

/// 그룹 색 고르기 팝오버 내용. 8색을 4×2로 보여 주고, 고르면 닫힌다.
struct GroupColorPalette: View {
    // @Binding: 바깥(그룹 모델)의 값을 빌려 와서 읽고 쓴다. 여기서 바꾸면 원본이 바뀐다.
    @Binding var color: GroupColor
    // dismiss: 지금 떠 있는 팝오버를 닫는 동작
    @Environment(\.dismiss) private var dismiss

    private let columns = 4

    var body: some View {
        let all = GroupColor.allCases
        // Grid: 행·열을 맞춰 배치하는 표 모양 레이아웃
        Grid(horizontalSpacing: Metrics.s8, verticalSpacing: Metrics.s8) {
            ForEach(0..<(all.count / columns), id: \.self) { row in
                GridRow {
                    ForEach(all[(row * columns)..<((row + 1) * columns)], id: \.self) { option in
                        swatch(option)
                    }
                }
            }
        }
        .padding(Metrics.s12)
        .background(Theme.pop)
    }

    private func swatch(_ option: GroupColor) -> some View {
        let isCurrent = option == color
        return Button {
            color = option
            dismiss()
        } label: {
            RoundedRectangle(cornerRadius: Metrics.radiusSidebarItem)
                .fill(option.color)
                .frame(width: 24, height: 24)
                .padding(Metrics.s4)
                .overlay {
                    // 지금 색에는 강조색 테두리
                    RoundedRectangle(cornerRadius: Metrics.radiusControl)
                        .strokeBorder(isCurrent ? Theme.accent : Color.clear, lineWidth: 2)
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(option.label)  // .help: 마우스를 올리면 뜨는 툴팁
        .accessibilityLabel(option.label)
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }
}

#Preview("다크") {
    @Previewable @State var color: GroupColor = .blue
    GroupColorPalette(color: $color)
        .preferredColorScheme(.dark)
}

#Preview("라이트") {
    @Previewable @State var color: GroupColor = .orange
    GroupColorPalette(color: $color)
        .preferredColorScheme(.light)
}
