import SwiftUI
import SwiftData

/// 상세 패널의 태그 편집: 붙은 태그를 이름순 칩으로 보여 주고, 끝에 "태그 추가" 입력 칸.
/// ↩ 또는 쉼표를 치면 태그를 붙이고 입력 칸을 비운다. 칩에 마우스를 올리면 나오는 x로 뗀다.
struct TagEditor: View {
    let item: TodoItem

    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var draft = ""
    @FocusState private var fieldFocused: Bool  // 커서가 입력 칸에 있는지

    var body: some View {
        FlowLayout(spacing: Metrics.s4) {
            ForEach(item.sortedTags) { tag in
                TagChip(name: tag.name) { remove(tag) }
                    // 새 칩은 살짝 커지며 나타난다. 동작 줄이기에서는 opacity만.
                    .transition(reduceMotion ? AnyTransition.opacity : AnyTransition.opacity.combined(with: .scale(scale: 0.9)))
            }
            TextField("태그 추가", text: $draft)
                .textFieldStyle(.plain)
                .font(Typography.caption)
                .foregroundStyle(Theme.ink)
                .frame(width: 72)
                .padding(.vertical, Metrics.s4)  // 칩과 같은 높이로 맞춘다
                .focused($fieldFocused)
                .onSubmit { commit() }
                // 쉼표를 치는 순간(또는 쉼표가 든 글을 붙여 넣으면) 바로 확정한다
                .onChange(of: draft) { _, newValue in
                    if newValue.contains(",") { commit() }
                }
                // 커서가 빠져나가면(다른 곳 클릭) 쓰던 글을 잃지 않게 확정한다
                .onChange(of: fieldFocused) { _, focused in
                    if !focused { commit() }
                }
                // 다른 할 일을 고르면 이 뷰가 사라진다. 그때도 남은 글을 확정한다.
                .onDisappear { commit() }
        }
    }

    private func commit() {
        let input = draft
        guard !input.isEmpty else { return }
        // 한글 조합 중에 글자 칸을 바로 비우면 마지막 음절이 남거나 사라질 수 있다.
        // 값은 먼저 읽어 두고, 비우는 일은 다음 차례로 미룬다.
        Task { @MainActor in draft = "" }
        withAnimation(Motion.standard(reduceMotion: reduceMotion)) {
            Self.addTags(from: input, to: item, in: modelContext)
        }
        save()
    }

    private func remove(_ tag: TodoTag) {
        withAnimation(Motion.standard(reduceMotion: reduceMotion)) {
            TagEditing.removeTag(tag, from: item, in: modelContext)
        }
        save()
    }

    private func save() {
        do {
            try modelContext.save()
        } catch {
            assertionFailure("저장 실패: \(error)")
        }
    }

    /// 쉼표로 나눈 이름마다 태그를 붙인다. 빈 조각은 건너뛴다.
    /// 기존 태그 목록은 저장소에서 바로 읽고, 이번에 만든 태그도 목록에 더해서
    /// 같은 새 이름이 두 번 나와도 태그가 둘 생기지 않게 한다.
    static func addTags(from input: String, to item: TodoItem, in context: ModelContext) {
        var existing = (try? context.fetch(FetchDescriptor<TodoTag>())) ?? []
        for part in input.split(separator: ",") {
            guard let tag = TagEditing.addTag(named: String(part), to: item, existing: existing, in: context)
            else { continue }
            // ===: 같은 객체인지 비교 (값이 아니라 참조 비교)
            if !existing.contains(where: { $0 === tag }) {
                existing.append(tag)
            }
        }
    }
}

/// 태그 칩 하나: `#이름` + 마우스를 올리면 보이는 x 버튼.
private struct TagChip: View {
    let name: String
    let onRemove: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHovering = false

    var body: some View {
        HStack(spacing: Metrics.s4) {
            Text("#\(name)")
                .font(Typography.caption)
                .foregroundStyle(Theme.muted)
                .lineLimit(1)
            // x 자리는 항상 비워 둔다. 나타날 때 칩 너비가 바뀌면 줄바꿈이 흔들리기 때문.
            Button(action: onRemove) {
                Image(systemName: "xmark")
                    .font(Typography.caption)
                    .imageScale(.small)
                    .foregroundStyle(Theme.subtle)
                    .frame(width: 12, height: 12)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .opacity(isHovering ? 1 : 0)
            .allowsHitTesting(isHovering)  // 안 보일 때는 눌리지 않게
            .help("태그 떼기")
        }
        .padding(.leading, Metrics.s8)
        .padding(.trailing, Metrics.s4)
        .padding(.vertical, Metrics.s4)
        .background(Theme.raise, in: Capsule())
        .overlay(Capsule().strokeBorder(Theme.line))
        // .onHover: 마우스가 올라오면 true, 나가면 false
        .onHover { hovering in
            withAnimation(Motion.standard(reduceMotion: reduceMotion)) {
                isHovering = hovering
            }
        }
        // 마우스를 못 쓰는 경우(VoiceOver)에도 뗄 수 있게 동작을 하나 붙인다.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("태그 \(name)")
        .accessibilityAction(named: "태그 떼기", onRemove)
    }
}

/// 자식 뷰를 가로로 늘어놓다가 줄 끝에 닿으면 다음 줄로 넘기는 레이아웃 (CSS flex-wrap과 비슷).
/// Layout 프로토콜: 자식 크기를 재고(sizeThatFits) 자리를 정해(placeSubviews) 직접 배치한다.
private struct FlowLayout: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(subviews, maxWidth: proposal.width ?? .infinity).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let origins = arrange(subviews, maxWidth: bounds.width).origins
        for (index, origin) in origins.enumerated() {
            subviews[index].place(
                at: CGPoint(x: bounds.minX + origin.x, y: bounds.minY + origin.y),
                proposal: .unspecified
            )
        }
    }

    /// 각 자식의 왼쪽 위 좌표와 전체 크기를 계산한다.
    private func arrange(_ subviews: Subviews, maxWidth: CGFloat) -> (origins: [CGPoint], size: CGSize) {
        var origins: [CGPoint] = []
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var widest: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            // 이 줄에 안 들어가면 다음 줄로 (줄의 첫 항목은 넘기지 않는다)
            if x > 0 && x + size.width > maxWidth {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            origins.append(CGPoint(x: x, y: y))
            widest = max(widest, x + size.width)
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return (origins, CGSize(width: widest, height: y + rowHeight))
    }
}

#Preview {
    let container = PreviewData.makeContainer()
    let descriptor = FetchDescriptor<TodoItem>(predicate: #Predicate { $0.title == "고객사A 운영 패치 배포" })
    let item = try? container.mainContext.fetch(descriptor).first
    VStack(alignment: .leading) {
        if let item {
            TagEditor(item: item)
        }
    }
    .padding(Metrics.s16)
    .frame(width: Metrics.detailWidth, alignment: .leading)
    .background(Theme.panel)
    .modelContainer(container)
    .preferredColorScheme(.dark)
}
