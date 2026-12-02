import SwiftUI

/// 중요도 4단계를 가로로 나란히 둔 선택.
struct PriorityPicker: View {
    @Binding var priority: Priority

    var body: some View {
        HStack(spacing: Metrics.s4) {
            ForEach(Priority.allCases, id: \.self) { level in
                let selected = level == priority
                Button {
                    priority = level
                } label: {
                    HStack(spacing: Metrics.s4) {
                        // "없음"은 막대가 안 보이므로 글자만
                        if level != .none { PriorityBars(priority: level) }
                        Text(level.label)
                            .font(Typography.caption)
                    }
                    .foregroundStyle(selected ? Theme.accent : Theme.muted)
                    .padding(.horizontal, Metrics.s8)
                    .padding(.vertical, Metrics.s4)
                    .background(
                        selected ? Theme.sel : Color.clear,
                        in: RoundedRectangle(cornerRadius: Metrics.radiusSidebarItem)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("중요도 \(level.label)")
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }
}

#Preview {
    @Previewable @State var priority = Priority.medium
    PriorityPicker(priority: $priority)
        .padding()
        .background(Theme.panel)
        .preferredColorScheme(.dark)
}
