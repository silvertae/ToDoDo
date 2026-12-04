import SwiftUI
import SwiftData

struct TaskTagFilterBar: View {
    let tags: [TaskTagFilter.Option]
    @Binding var selectedTag: TaskTagFilter.Option?

    var body: some View {
        if !tags.isEmpty {
            ScrollViewReader { proxy in
                ScrollView(.horizontal) {
                    HStack(spacing: Metrics.s8) {
                        chip("전체", label: "전체 태그", isSelected: selectedTag == nil) {
                            selectedTag = nil
                        }
                        ForEach(tags) { tag in
                            chip("#\(tag.name)", label: "태그 \(tag.name)", isSelected: selectedTag?.id == tag.id) {
                                selectedTag = selectedTag?.id == tag.id ? nil : tag
                            }
                        }
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .scrollIndicators(.hidden)
                .accessibilityLabel("태그 필터")
                .onChange(of: selectedTag?.id, initial: true) { _, id in
                    if let id { proxy.scrollTo(id, anchor: .center) }
                }
            }
        }
    }

    private func chip(_ title: String, label: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(Typography.caption.weight(isSelected ? .medium : .regular))
                .foregroundStyle(isSelected ? Theme.onAccent : Theme.muted)
                .lineLimit(1)
                .frame(maxWidth: Metrics.s32 * 6)
                .padding(.horizontal, Metrics.s12)
                .padding(.vertical, Metrics.s4)
                .background(isSelected ? Theme.accent : Theme.raise, in: Capsule())
                .overlay(Capsule().strokeBorder(isSelected ? Color.clear : Theme.line))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .help(label)
        .accessibilityLabel(label)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
