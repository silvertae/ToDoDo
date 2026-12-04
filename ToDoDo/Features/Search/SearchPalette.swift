import SwiftUI
import SwiftData

/// ⌘K 검색 창. 메인 화면 위쪽 가운데에 뜨는 팝오버 모양의 카드.
/// 바깥은 투명한 클릭 영역이라 누르면 닫힌다 (화면을 어둡게 덮지 않는다).
struct SearchPalette: View {
    let onOpenResult: () -> Void
    @Environment(AppState.self) private var appState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    // @Query: SwiftData에서 목록을 읽어 온다. 데이터가 바뀌면 자동으로 다시 그려진다.
    @Query private var items: [TodoItem]
    @Query(sort: \TodoGroup.order) private var groups: [TodoGroup]
    @Query(sort: \TodoProject.name) private var projects: [TodoProject]
    @Query(sort: \TodoTag.name) private var tags: [TodoTag]

    @State private var query: String
    @State private var highlighted = 0
    /// 입력과 @Query 데이터로부터 매번 계산한다 (할 일은 SearchMatcher가 50개로 제한).
    private var results: Results { compute(query) }
    @FocusState private var fieldFocused: Bool

    /// 프리뷰에서 입력이 든 모습을 보려고 처음 입력값을 받을 수 있게 한다.
    init(initialQuery: String = "", onOpenResult: @escaping () -> Void = {}) {
        _query = State(initialValue: initialQuery)
        self.onOpenResult = onOpenResult
    }

    /// 한 줄이 가리키는 것: 이동할 곳 또는 할 일
    enum Entry: Identifiable {
        case destination(SidebarSelection)
        case item(TodoItem)

        var id: String {
            switch self {
            case .destination(let selection): "d-\(selection.hashValue)"
            case .item(let item): "i-\(item.persistentModelID.hashValue)"
            }
        }
    }

    struct Results {
        var destinations: [SidebarSelection] = []
        var items: [TodoItem] = []
        var entries: [Entry] { destinations.map(Entry.destination) + items.map(Entry.item) }
    }

    var body: some View {
        ZStack(alignment: .top) {
            // 바깥 클릭 영역: 투명해도 클릭은 받도록 contentShape를 준다.
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture { close() }

            card
                .frame(maxWidth: 560)
                .padding(.horizontal, Metrics.s12)
                .padding(.top, Metrics.s32)
        }
        .onAppear {
            fieldFocused = true
            // 창이 나타나는 순간엔 포커스가 무시될 수 있어 다음 차례에 한 번 더 준다.
            Task { @MainActor in fieldFocused = true }
        }
    }

    // MARK: - 카드

    private var card: some View {
        ScrollViewReader { proxy in
            VStack(spacing: 0) {
                searchBar(scrollProxy: proxy)
                Divider().overlay(Theme.line)
                resultList
            }
        }
        .background(Theme.pop)
        // 결과 수가 줄면 하이라이트가 범위를 벗어나지 않게 맞춘다.
        .onChange(of: results.entries.count) { _, count in
            highlighted = min(highlighted, max(count - 1, 0))
        }
        .overlay(RoundedRectangle(cornerRadius: Metrics.radiusCard).strokeBorder(Theme.line))
        .clipShape(RoundedRectangle(cornerRadius: Metrics.radiusCard))
        .shadow(color: .black.opacity(0.25), radius: 12, y: 8)
    }

    private func searchBar(scrollProxy: ScrollViewProxy) -> some View {
        HStack(spacing: Metrics.s8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 13))
                .foregroundStyle(Theme.subtle)
            TextField("검색", text: $query)
                .textFieldStyle(.plain)
                .font(Typography.taskTitle)
                .foregroundStyle(Theme.ink)
                .focused($fieldFocused)
                .onChange(of: query) { _, _ in
                    highlighted = 0
                }
                // ↩: 한글 조합 중인 마지막 글자까지 읽도록, 지금 입력값으로 다시 계산해서 연다.
                .onSubmit { openHighlighted() }
                // .onKeyPress: 텍스트 칸이 포커스를 가진 동안 ↑↓를 받는다 (칸 안의 커서 이동 대신 하이라이트 이동).
                .onKeyPress(.upArrow) {
                    moveHighlight(by: -1, scrollProxy: scrollProxy)
                    return .handled
                }
                .onKeyPress(.downArrow) {
                    moveHighlight(by: 1, scrollProxy: scrollProxy)
                    return .handled
                }
                // .onExitCommand: macOS에서 Esc를 눌렀을 때 불린다.
                .onExitCommand { close() }
            Text("esc")
                .font(Typography.mono)
                .foregroundStyle(Theme.subtle)
        }
        .padding(.horizontal, Metrics.s16)
        .padding(.vertical, Metrics.s12)
    }

    private var resultList: some View {
        let results = results
        return ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if !results.destinations.isEmpty {
                    sectionLabel("이동")
                    ForEach(Array(results.destinations.enumerated()), id: \.element) { offset, destination in
                        destinationRow(destination, index: offset)
                    }
                }
                if !results.items.isEmpty {
                    sectionLabel("할 일")
                    ForEach(Array(results.items.enumerated()), id: \.element.persistentModelID) { offset, item in
                        itemRow(item, index: results.destinations.count + offset)
                    }
                }
                if results.destinations.isEmpty && results.items.isEmpty {
                    sectionLabel("검색 결과 없음")
                }
            }
            .padding(Metrics.s4)
        }
        .frame(maxHeight: 400)
    }

    // 사이드바 섹션 라벨과 같은 모양
    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(Typography.caption.weight(.medium))
            .tracking(Typography.sectionLabelTracking)
            .foregroundStyle(Theme.subtle)
            .padding(.horizontal, Metrics.s12)
            .padding(.top, Metrics.s12)
            .padding(.bottom, Metrics.s4)
    }

    // MARK: - 줄

    private func destinationRow(_ destination: SidebarSelection, index: Int) -> some View {
        row(index: index, id: Entry.destination(destination).id) {
            open(destination: destination, itemID: nil)
        } content: {
            HStack(spacing: Metrics.s8) {
                destinationIcon(destination)
                Text(destinationName(destination))
                    .font(Typography.sidebarItem)
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
        }
    }

    private func itemRow(_ item: TodoItem, index: Int) -> some View {
        row(index: index, id: Entry.item(item).id) {
            open(destination: SearchMatcher.destination(for: item), itemID: item.persistentModelID)
        } content: {
            VStack(alignment: .leading, spacing: 2) {
                Text(item.displayTitle)
                    .font(Typography.sidebarItem)
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                HStack(spacing: Metrics.s8) {
                    Text(item.project?.name ?? item.effectiveGroup?.name ?? "미분류")
                    if item.isCompleted { Text("완료") }
                }
                .font(Typography.caption)
                .foregroundStyle(Theme.subtle)
                .lineLimit(1)
            }
        }
    }

    /// 줄 공통 틀: 하이라이트 줄은 목록의 선택 줄과 같은 raise 바탕 + focusRing 테두리.
    /// @ViewBuilder: 클로저 안에서 뷰를 여러 개 나열할 수 있게 한다.
    private func row<Content: View>(index: Int, id: String, action: @escaping () -> Void,
                                    @ViewBuilder content: () -> Content) -> some View {
        let isHighlighted = index == highlighted
        return Button(action: action) {
            content()
                .padding(.horizontal, Metrics.s12)
                .padding(.vertical, Metrics.s8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(isHighlighted ? Theme.raise : Color.clear,
                            in: RoundedRectangle(cornerRadius: Metrics.radiusSidebarItem))
                .overlay {
                    if isHighlighted {
                        RoundedRectangle(cornerRadius: Metrics.radiusSidebarItem)
                            .strokeBorder(Theme.focusRing, lineWidth: 2)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .id(id)
    }

    @ViewBuilder
    private func destinationIcon(_ destination: SidebarSelection) -> some View {
        switch destination {
        case .smart(let list):
            Image(systemName: list.symbol)
                .font(.system(size: 13))
                .foregroundStyle(Theme.subtle)
                .frame(width: 14)
        case .group(let id):
            dot(groups.first { $0.persistentModelID == id }?.color.color ?? Theme.off)
        case .project(let id):
            Image(systemName: "folder")
                .font(.system(size: 13))
                .foregroundStyle(projects.first { $0.persistentModelID == id }?.group?.color.color ?? Theme.subtle)
                .frame(width: 14)
        case .unclassified:
            dot(Theme.off)
        case .tag:
            Color.clear.frame(width: 14, height: 14)
        }
    }

    private func dot(_ color: Color) -> some View {
        RoundedRectangle(cornerRadius: 3)
            .fill(color)
            .frame(width: 10, height: 10)
            .frame(width: 14)
    }

    private func destinationName(_ destination: SidebarSelection) -> String {
        switch destination {
        case .smart(let list): list.title
        case .group(let id): groups.first { $0.persistentModelID == id }?.name ?? ""
        case .project(let id): projects.first { $0.persistentModelID == id }?.name ?? ""
        case .unclassified: "미분류"
        case .tag(let id): "#" + (tags.first { $0.persistentModelID == id }?.name ?? "")
        }
    }

    // MARK: - 동작

    private func moveHighlight(by step: Int, scrollProxy: ScrollViewProxy) {
        let entries = results.entries
        guard !entries.isEmpty else { return }
        highlighted = min(max(highlighted + step, 0), entries.count - 1)
        scrollProxy.scrollTo(entries[highlighted].id)
    }

    private func compute(_ text: String) -> Results {
        let hasUnclassified = appState.rules.count(in: nil, from: items) > 0
        let destinations = SearchMatcher.destinations(matching: text, groups: groups, tags: tags,
                                                      hasUnclassified: hasUnclassified, projects: projects)
        return Results(destinations: destinations, items: SearchMatcher.items(matching: text, in: items))
    }

    private func openHighlighted() {
        // 읽는 순간의 입력으로 다시 계산한다 (한글 조합이 끝난 마지막 글자까지 포함).
        let entries = compute(query).entries
        guard entries.indices.contains(highlighted) else { return }
        switch entries[highlighted] {
        case .destination(let destination):
            open(destination: destination, itemID: nil)
        case .item(let item):
            open(destination: SearchMatcher.destination(for: item), itemID: item.persistentModelID)
        }
    }

    private func open(destination: SidebarSelection, itemID: PersistentIdentifier?) {
        withAnimation(Motion.standard(reduceMotion: reduceMotion)) {
            onOpenResult()
            appState.openSearchResult(destination, itemID: itemID)
        }
    }

    private func close() {
        withAnimation(Motion.standard(reduceMotion: reduceMotion)) {
            appState.isSearchPresented = false
        }
        appState.requestListFocus()
    }
}

// 프리뷰: 빈 입력 / "패치" 입력, 다크·라이트
private struct SearchPalettePreview: View {
    let query: String
    let scheme: ColorScheme
    @State private var container = PreviewData.makeContainer()  // 다시 만들어지지 않게 @State로 고정

    var body: some View {
        SearchPalette(initialQuery: query)
            .environment(PreviewData.sampleState(in: container))
            .modelContainer(container)
            .frame(width: 800, height: 600)
            .background(Theme.panel)
            .preferredColorScheme(scheme)
    }
}

#Preview("빈 입력 다크") { SearchPalettePreview(query: "", scheme: .dark) }
#Preview("빈 입력 라이트") { SearchPalettePreview(query: "", scheme: .light) }
#Preview("패치 다크") { SearchPalettePreview(query: "패치", scheme: .dark) }
#Preview("패치 라이트") { SearchPalettePreview(query: "패치", scheme: .light) }
