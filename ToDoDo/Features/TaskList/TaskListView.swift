import SwiftUI
import SwiftData

/// 가운데 목록: 날짜·제목·새 할 일 버튼 → 카드 안의 할 일들 → 단축키 안내 줄.
struct TaskListView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query private var items: [TodoItem]
    @Query(sort: \TodoGroup.order) private var groups: [TodoGroup]
    @Query private var tags: [TodoTag]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            ScrollView {
                let sections = TaskListSections.make(
                    selection: appState.sidebar, items: items, groups: groups, tags: tags,
                    rules: appState.rules, dueText: appState.dueText)
                if sections.allSatisfy(\.items.isEmpty) {
                    Text("할 일이 없습니다")
                        .font(Typography.sidebarItem)
                        .foregroundStyle(Theme.subtle)
                        .frame(maxWidth: .infinity)
                        .padding(.top, Metrics.s32)
                } else {
                    card(sections)
                        .padding(.horizontal, Metrics.s24)
                        .padding(.bottom, Metrics.s16)
                }
            }
            ShortcutHintBar(completedToday: completedTodayCount)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.bg)
    }

    // MARK: - 머리글

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: Metrics.s4) {
                Text(dateText)
                    .font(Typography.sidebarItem.weight(.medium))
                    .tracking(Typography.sectionLabelTracking)
                    .foregroundStyle(Theme.subtle)
                Text(listTitle)
                    .font(Typography.listTitle)
                    .tracking(Typography.listTitleTracking)
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
            }
            Spacer()
            Button(action: addItem) {
                HStack(spacing: Metrics.s4) {
                    Text("새 할 일").font(Typography.taskTitle.weight(.medium))
                    Text("⌘N").font(Typography.mono).opacity(0.8)
                }
                .foregroundStyle(Theme.onAccent)
                .padding(.horizontal, Metrics.s12)
                .padding(.vertical, Metrics.s8)
                .background(Theme.accent, in: RoundedRectangle(cornerRadius: Metrics.radiusControl))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, Metrics.s32)
        .padding(.top, Metrics.s32)
        .padding(.bottom, Metrics.s24)
    }

    // "12월 2일 수요일"
    private var dateText: String {
        let style = Date.VerbatimFormatStyle(
            format: "\(month: .defaultDigits)월 \(day: .defaultDigits)일 \(weekday: .wide)",
            locale: Locale(identifier: "ko_KR"),
            timeZone: appState.calendar.timeZone,
            calendar: appState.calendar)
        return appState.today.formatted(style)
    }

    private var listTitle: String {
        switch appState.sidebar {
        case .smart(let list):
            return list.title
        case .group(let id):
            return groups.first { $0.persistentModelID == id }?.name ?? "그룹"
        case .unclassified:
            return "미분류"
        case .tag(let id):
            return tags.first { $0.persistentModelID == id }.map { "#\($0.name)" } ?? "태그"
        }
    }

    // MARK: - 카드

    private func card(_ sections: [TaskListSection]) -> some View {
        // LazyVStack: 화면에 보이는 줄만 만든다 (할 일이 많아도 빠르게)
        LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(sections.filter { !$0.items.isEmpty }) { section in
                if let title = section.title {
                    Text(title)
                        .font(Typography.caption.weight(.medium))
                        .tracking(Typography.sectionLabelTracking)
                        .foregroundStyle(Theme.subtle)
                        .padding(.horizontal, Metrics.s16)
                        .padding(.top, Metrics.s12)
                        .padding(.bottom, Metrics.s4)
                }
                ForEach(section.items) { item in
                    TaskRowView(item: item, isSelected: appState.selectedItemID == item.persistentModelID)
                    Rectangle().fill(Theme.line).frame(height: 1)  // 줄 사이 구분선
                }
            }
        }
        .background(Theme.card)
        // clipShape: 카드 모서리 밖으로 나가는 줄 배경을 잘라 낸다
        .clipShape(RoundedRectangle(cornerRadius: Metrics.radiusCard))
        .overlay(RoundedRectangle(cornerRadius: Metrics.radiusCard).strokeBorder(Theme.line))
    }

    private var completedTodayCount: Int {
        items.filter { item in
            guard let done = item.completedAt else { return false }
            return appState.calendar.isDate(done, inSameDayAs: appState.today)
        }.count
    }

    private func addItem() {
        withAnimation(Motion.standard(reduceMotion: reduceMotion)) {
            _ = appState.makeNewItem(in: modelContext, groups: groups, tags: tags)
        }
    }
}

#Preview {
    let container = PreviewData.makeContainer()
    TaskListView()
        .environment(PreviewData.sampleState(in: container))
        .modelContainer(container)
        .frame(width: 684, height: 800)
}
