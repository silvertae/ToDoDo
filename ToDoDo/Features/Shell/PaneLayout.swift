import CoreGraphics

enum MainPane {
    case sidebar, list

    var minimumWidth: CGFloat {
        switch self {
        case .sidebar: 180
        case .list: 420
        }
    }
}

struct PaneLayout {
    static let dividerWidth = Metrics.s8

    private(set) var sidebarIsVisible = true
    private var sidebarWidth = Metrics.sidebarWidth

    var minimumWidth: CGFloat {
        MainPane.list.minimumWidth + (sidebarIsVisible ? MainPane.sidebar.minimumWidth + Self.dividerWidth : 0)
    }

    mutating func toggle(_ pane: MainPane) {
        if pane == .sidebar { sidebarIsVisible.toggle() }
    }

    func widths(in windowWidth: CGFloat) -> [MainPane: CGFloat] {
        let window = max(windowWidth, minimumWidth)
        guard sidebarIsVisible else { return [.list: window] }
        let sidebar = min(sidebarWidth, maximumSidebarWidth(in: window))
        return [.sidebar: sidebar, .list: window - Self.dividerWidth - sidebar]
    }

    mutating func resize(_ pane: MainPane, width: CGFloat, in windowWidth: CGFloat) {
        guard pane == .sidebar, sidebarIsVisible else { return }
        sidebarWidth = max(MainPane.sidebar.minimumWidth, min(width, maximumSidebarWidth(in: windowWidth)))
    }

    private func maximumSidebarWidth(in windowWidth: CGFloat) -> CGFloat {
        max(windowWidth, minimumWidth) - Self.dividerWidth - MainPane.list.minimumWidth
    }
}
