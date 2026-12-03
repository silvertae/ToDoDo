import SwiftUI

/// 너비에 맞춰 중요도 4단계를 한 줄 또는 두 줄로 보여 준다.
struct PriorityPicker: View {
    @Binding var priority: Priority

    var body: some View {
        ViewThatFits(in: .horizontal) {
            row(Priority.allCases)
            VStack(alignment: .leading, spacing: Metrics.s4) {
                row(Array(Priority.allCases.prefix(2)))
                row(Array(Priority.allCases.dropFirst(2)))
            }
        }
    }

    private func row(_ levels: [Priority]) -> some View {
        HStack(spacing: Metrics.s4) {
            ForEach(levels, id: \.self) { level in
                let selected = level == priority
                Button {
                    priority = level
                } label: {
                    HStack(spacing: Metrics.s4) {
                        if level != .none { PriorityBars(priority: level) }
                        Text(level.label).font(Typography.caption)
                    }
                    .fixedSize()
                    .foregroundStyle(selected ? Theme.accent : Theme.muted)
                    .padding(.horizontal, Metrics.s8)
                    .padding(.vertical, Metrics.s4)
                    .background(selected ? Theme.sel : Color.clear,
                                in: RoundedRectangle(cornerRadius: Metrics.radiusSidebarItem))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("중요도 \(level.label)")
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .fixedSize(horizontal: true, vertical: false)
    }
}

#Preview {
    @Previewable @State var priority = Priority.medium
    PriorityPicker(priority: $priority)
        .padding()
        .background(Theme.panel)
        .preferredColorScheme(.dark)
}
