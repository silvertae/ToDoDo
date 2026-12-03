import CoreGraphics

enum MainPane: CaseIterable {
    case sidebar, list, detail

    var minimumWidth: CGFloat {
        switch self {
        case .sidebar: 180
        case .list: 420
        case .detail: 300
        }
    }
}

struct PaneLayout {
    static let dividerWidth = Metrics.s8

    private(set) var visible = Set(MainPane.allCases)
    private var sidebarWidth = Metrics.sidebarWidth
    private var detailWidth = Metrics.detailWidth

    private var dividerSpace: CGFloat { CGFloat(visible.count - 1) * Self.dividerWidth }

    var minimumWidth: CGFloat {
        visible.reduce(dividerSpace) { $0 + $1.minimumWidth }
    }

    func canToggle(_ pane: MainPane) -> Bool {
        visible.count > 1 || !visible.contains(pane)
    }

    mutating func toggle(_ pane: MainPane) {
        guard canToggle(pane) else { return }
        if visible.remove(pane) == nil { show(pane) }
    }

    mutating func show(_ pane: MainPane) {
        visible.insert(pane)
    }

    func widths(in windowWidth: CGFloat) -> [MainPane: CGFloat] {
        let available = max(windowWidth, minimumWidth) - dividerSpace
        if visible.count == 1, let pane = visible.first { return [pane: available] }

        // 목록이 보이면 두 옆 패널의 너비를 먼저 정하고 나머지를 목록에 준다.
        // 목록이 접혀 있으면 상세가 남은 공간을 채운다.
        let list = visible.contains(.list)
        let sidebar = visible.contains(.sidebar)
        let detail = visible.contains(.detail)
        var result: [MainPane: CGFloat] = [:]
        if list && detail {
            let reserved = MainPane.list.minimumWidth + (sidebar ? MainPane.sidebar.minimumWidth : 0)
            result[.detail] = min(detailWidth, available - reserved)
        }
        if sidebar {
            let reserved = list ? MainPane.list.minimumWidth + (result[.detail] ?? 0) : MainPane.detail.minimumWidth
            result[.sidebar] = min(sidebarWidth, available - reserved)
        }
        result[list ? .list : .detail] = available - (result[.sidebar] ?? 0) - (result[.detail] ?? 0)
        return result
    }

    mutating func resize(_ pane: MainPane, width: CGFloat, in windowWidth: CGFloat) {
        guard visible.count > 1, visible.contains(pane) else { return }
        let current = widths(in: windowWidth)
        let available = max(windowWidth, minimumWidth) - dividerSpace
        switch pane {
        case .sidebar:
            let reserved = visible.contains(.list)
                ? MainPane.list.minimumWidth + (current[.detail] ?? 0)
                : MainPane.detail.minimumWidth
            sidebarWidth = max(pane.minimumWidth, min(width, available - reserved))
        case .detail:
            guard visible.contains(.list) else { return }
            let reserved = MainPane.list.minimumWidth + (current[.sidebar] ?? 0)
            detailWidth = max(pane.minimumWidth, min(width, available - reserved))
        case .list:
            break  // 목록의 너비는 양옆 경계선으로 조절한다.
        }
    }
}
