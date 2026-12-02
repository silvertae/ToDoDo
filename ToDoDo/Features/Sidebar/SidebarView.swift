import SwiftUI
import SwiftData

/// 왼쪽 사이드바: 검색 자리 → 자동 목록 → 그룹 → 미분류 → 태그 → 외관 전환.
struct SidebarView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("appearance") private var appearance: AppearanceMode = .system
    // @Query: 저장소에서 모델을 읽어 오고, 바뀌면 화면을 자동으로 다시 그린다.
    @Query private var items: [TodoItem]
    @Query(sort: \TodoGroup.order) private var groups: [TodoGroup]
    @Query(sort: \TodoTag.name) private var tags: [TodoTag]

    var body: some View {
        let rules = appState.rules  // 줄마다 새로 만들지 않도록 한 번만
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    searchField
                        .padding(.bottom, Metrics.s12)

                    ForEach(SmartList.allCases) { list in
                        SidebarRow(
                            title: list.title,
                            count: list == .logbook ? nil : rules.count(for: list, from: items),
                            isSelected: appState.sidebar == .smart(list)
                        ) { selected in
                            Image(systemName: list.symbol)
                                .font(.system(size: 13))
                                .foregroundStyle(selected ? Theme.accent : Theme.subtle)
                        } action: {
                            appState.sidebar = .smart(list)
                        }
                    }

                    if !groups.isEmpty {
                        sectionLabel("그룹")
                        ForEach(groups) { group in
                            SidebarRow(
                                title: group.name,
                                count: rules.count(in: group, from: items),
                                isSelected: appState.sidebar == .group(group.persistentModelID)
                            ) { _ in
                                colorDot(group.color.color)
                            } action: {
                                appState.sidebar = .group(group.persistentModelID)
                            }
                        }
                    }

                    // 미분류: 미완료 할 일이 있을 때만
                    let unclassified = rules.count(in: nil, from: items)
                    if unclassified > 0 {
                        SidebarRow(title: "미분류", count: unclassified,
                                   isSelected: appState.sidebar == .unclassified) { _ in
                            colorDot(Theme.off)
                        } action: {
                            appState.sidebar = .unclassified
                        }
                    }

                    if !tags.isEmpty {
                        sectionLabel("태그")
                        ForEach(tags) { tag in
                            SidebarRow(title: "#\(tag.name)", count: nil,
                                       isSelected: appState.sidebar == .tag(tag.persistentModelID)) { _ in
                                EmptyView()
                            } action: {
                                appState.sidebar = .tag(tag.persistentModelID)
                            }
                        }
                    }
                }
                .padding(.horizontal, Metrics.s8)
                .padding(.top, Metrics.s12)
            }
            appearanceSwitch
                .padding(Metrics.s8)
        }
        .background(Theme.side)
    }

    // 검색 자리 (계획 4 전까지 동작 없음)
    private var searchField: some View {
        HStack(spacing: Metrics.s8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 12))
                .foregroundStyle(Theme.subtle)
            Text("검색")
                .font(Typography.sidebarItem)
                .foregroundStyle(Theme.subtle)
            Spacer()
            Text("⌘K")
                .font(Typography.mono)
                .foregroundStyle(Theme.subtle)
        }
        .padding(.horizontal, Metrics.s12)
        .padding(.vertical, Metrics.s8)
        .background(Theme.raise, in: RoundedRectangle(cornerRadius: Metrics.radiusControl))
        .overlay(RoundedRectangle(cornerRadius: Metrics.radiusControl).strokeBorder(Theme.line))
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(Typography.caption.weight(.medium))
            .tracking(Typography.sectionLabelTracking)
            .foregroundStyle(Theme.subtle)
            .padding(.horizontal, Metrics.s12)
            .padding(.top, Metrics.s16)
            .padding(.bottom, Metrics.s4)
    }

    private func colorDot(_ color: Color) -> some View {
        RoundedRectangle(cornerRadius: 3)
            .fill(color)
            .frame(width: 10, height: 10)
            .frame(width: 14)
    }

    // 하단 라이트/다크 세그먼트. 지금 보이는 모드 쪽이 켜져 보인다.
    private var appearanceSwitch: some View {
        HStack(spacing: Metrics.s4) {
            appearanceButton(.light, title: "라이트", symbol: "sun.max")
            appearanceButton(.dark, title: "다크", symbol: "moon")
        }
        .padding(Metrics.s4)
        .background(Theme.raise, in: RoundedRectangle(cornerRadius: Metrics.radiusControl))
        .overlay(RoundedRectangle(cornerRadius: Metrics.radiusControl).strokeBorder(Theme.line))
    }

    private func appearanceButton(_ mode: AppearanceMode, title: String, symbol: String) -> some View {
        let isOn = mode.colorScheme == colorScheme
        return Button {
            appearance = mode
        } label: {
            HStack(spacing: Metrics.s8) {
                Image(systemName: symbol)
                Text(title)
            }
            .font(Typography.caption)
            .foregroundStyle(isOn ? Theme.ink : Theme.subtle)
            .frame(maxWidth: .infinity)
            .padding(.vertical, Metrics.s8)
            .background(isOn ? Theme.card : Color.clear,
                        in: RoundedRectangle(cornerRadius: Metrics.radiusSidebarItem))
            .contentShape(Rectangle())  // 빈 곳을 눌러도 버튼이 반응하게
        }
        .buttonStyle(.plain)
    }
}

/// 사이드바 한 줄. leading: 앞쪽 아이콘을 만드는 클로저(선택 여부를 받는다).
private struct SidebarRow<Leading: View>: View {
    let title: String
    let count: Int?
    let isSelected: Bool
    // @ViewBuilder: 클로저 안에서 if 등으로 뷰를 조립할 수 있게 한다.
    @ViewBuilder let leading: (Bool) -> Leading
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Metrics.s8) {
                leading(isSelected)
                Text(title)
                    .font(isSelected ? Typography.sidebarItemSelected : Typography.sidebarItem)
                    .foregroundStyle(isSelected ? Theme.ink : Theme.muted)
                    .lineLimit(1)
                Spacer(minLength: Metrics.s4)
                if let count {
                    Text("\(count)")
                        .font(Typography.caption)
                        .foregroundStyle(Theme.subtle)
                }
            }
            .padding(.horizontal, Metrics.s8)
            .padding(.vertical, Metrics.s8)
            .background(isSelected ? Theme.sel : Color.clear,
                        in: RoundedRectangle(cornerRadius: Metrics.radiusSidebarItem))
            .overlay {
                if isSelected {
                    RoundedRectangle(cornerRadius: Metrics.radiusSidebarItem).strokeBorder(Theme.line)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    SidebarView()
        .environment(AppState())
        .modelContainer(PreviewData.makeContainer())
        .frame(width: Metrics.sidebarWidth, height: 700)
}
