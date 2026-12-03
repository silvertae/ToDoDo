import AppKit
import Carbon.HIToolbox  // 물리 키 번호 상수(kVK_ANSI_A 등)
import SwiftUI
import SwiftData

/// Quick Entry용 떠 있는 창.
/// NSPanel: 보조 창 종류. .nonactivatingPanel이면 눌러도 우리 앱이 앞으로 나오지 않아,
/// 쓰던 앱(Safari 등)이 계속 앞에 남은 채로 글자를 입력받을 수 있다.
final class QuickEntryPanel: NSPanel {
    init() {
        super.init(
            contentRect: .zero,
            styleMask: [.nonactivatingPanel, .titled, .fullSizeContentView],
            backing: .buffered,
            defer: true
        )
        // 제목 막대는 숨기고 투명하게: 모양은 SwiftUI 카드가 그린다.
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        standardWindowButton(.closeButton)?.isHidden = true
        standardWindowButton(.miniaturizeButton)?.isHidden = true
        standardWindowButton(.zoomButton)?.isHidden = true
        // 다른 창들 위에 뜨고, 모든 데스크톱(Space)과 전체 화면 앱 위에서도 열린다.
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        // 우리 앱이 비활성이어도 숨지 않는다 (애초에 앱을 활성화하지 않으므로 꼭 필요)
        hidesOnDeactivate = false
        isMovableByWindowBackground = true
        // 바탕 투명: 창 자체의 배경·그림자는 끄고 카드 모양과 그림자는 SwiftUI가 그린다.
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        // 닫아도(orderOut) 창 객체는 컨트롤러가 다시 쓴다.
        isReleasedWhenClosed = false
    }

    // override: 부모 클래스(NSPanel)의 동작을 바꾼다.
    // 제목 막대가 안 보이는 창은 기본적으로 key가 될 수 없어 글자 입력을 못 받으므로 true로 둔다.
    override var canBecomeKey: Bool { true }

    /// ⌘ 단축키(key equivalent) 처리.
    /// AppKit은 ⌘ 조합을 먼저 key 창의 performKeyEquivalent에 묻고, 아무도 처리하지 않으면(false)
    /// 그다음에 메뉴 막대(mainMenu)로 보낸다. 그러면 숨은 메인 창의 메뉴 명령(⌘N, ⌘1 등)이 실행될 수 있다.
    /// 그래서 편집 기본 키(⌘A/C/V/X/Z, ⇧⌘Z)와 ⌘Q만 메뉴로 넘기고, 나머지 ⌘ 조합은 여기서 삼킨다.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        // 창 안의 뷰(입력칸 등)가 먼저 처리할 기회를 갖는다.
        if super.performKeyEquivalent(with: event) { return true }
        // 장치별 비트 등을 걷고 ⌘⇧⌥⌃만 본다.
        let modifiers = event.modifierFlags.intersection([.command, .shift, .option, .control])
        guard modifiers.contains(.command) else { return false }
        // 글자 대신 물리 키 번호(keyCode)로 비교한다. 한글 입력 상태에서는 글자가 자모로 올 수 있어서다.
        // kVK_ANSI_*: Carbon이 정한 키보드 자판 위치 번호 (A, C, V, X, Z, Q 자리)
        let key = Int(event.keyCode)
        let editKeys = [kVK_ANSI_A, kVK_ANSI_C, kVK_ANSI_V, kVK_ANSI_X, kVK_ANSI_Z, kVK_ANSI_Q]
        let passesToMenu: Bool
        switch modifiers {
        case [.command]: passesToMenu = editKeys.contains(key)
        case [.command, .shift]: passesToMenu = key == kVK_ANSI_Z  // ⇧⌘Z 다시 실행
        default: passesToMenu = false
        }
        // true를 돌려주면 "처리했다"는 뜻이라 메뉴로 가지 않는다.
        return !passesToMenu
    }
}

/// 컨트롤러 → 뷰 신호. @Observable: 값이 바뀌면 이 값을 읽는 SwiftUI 뷰가 알아챈다.
@Observable
final class QuickEntrySession {
    /// 창을 닫기 시작했다. 뷰는 이때 열린 팝오버를 내린다.
    var isClosing = false
}

/// Quick Entry 창을 열고 닫는다. 앱 전체에서 하나만 만들어 쓴다.
final class QuickEntryPanelController {
    private let container: ModelContainer
    /// 처음 열 때 만든다 (앱 시작 중에는 만들지 않는다). nil이면 한 번도 안 연 상태.
    private var panel: QuickEntryPanel?
    /// NotificationCenter 관찰 등록 표. 컨트롤러가 사라질 때 해제한다.
    private var resignKeyObserver: NSObjectProtocol?

    init(container: ModelContainer) {
        self.container = container
        // 우리 앱의 어떤 창이든 key(키 입력 받는 창)를 잃으면 알림이 온다 (object: nil = 모든 창).
        // 바로 판단하면 새 key 창이 아직 정해지지 않았을 수 있어, 한 차례 미뤄서 확인한다.
        resignKeyObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didResignKeyNotification, object: nil, queue: .main
        ) { [weak self] _ in
            // weak self: 컨트롤러가 이미 사라졌으면 아무것도 하지 않는다 (서로 붙잡는 순환 방지).
            guard let self else { return }
            Task { @MainActor in self.closeIfFocusLeft() }
        }
    }

    // deinit: 객체가 메모리에서 사라질 때 불린다 (앱이 끝날 때까지 살아 있지만 정리 습관으로 둔다).
    deinit {
        if let resignKeyObserver {
            NotificationCenter.default.removeObserver(resignKeyObserver)
        }
    }

    /// 전역 단축키: 열려 있으면 닫고, 닫혀 있으면 연다.
    func toggle() {
        if panel?.isVisible == true {
            close()
        } else {
            open()
        }
    }

    func close() {
        // guard let: panel이 nil이면(한 번도 안 열었으면) 할 일이 없다.
        guard let panel, panel.isVisible else { return }
        // 1) 뷰에 알려 열린 팝오버(날짜·그룹)의 열림 상태를 먼저 내린다.
        session?.isClosing = true
        session = nil
        // 2) 창을 숨긴다 (자식 창인 팝오버도 함께 숨는다).
        panel.orderOut(nil)
        // 3) 다음 차례(SwiftUI가 팝오버를 정상적으로 닫은 뒤)에 SwiftUI 뷰를 떼어 낸다.
        //    다음에 열 때 새 뷰로 빈 입력부터 시작한다.
        //    그 사이 다시 열었으면 새 뷰를 지우면 안 되므로, 지금 뷰 그대로일 때만 뗀다.
        let closingView = panel.contentView
        Task { @MainActor [panel] in
            if panel.contentView === closingView, !panel.isVisible {
                panel.contentView = nil
            }
        }
    }

    /// 지금 열린 창의 신호 통로. 열 때마다 새로 만든다.
    private var session: QuickEntrySession?

    private func open() {
        // 처음 열 때만 만든다 (지연 생성)
        let panel = self.panel ?? QuickEntryPanel()
        self.panel = panel
        // 앱 외관 설정을 창에 적용한다. 일반 NSPanel 안의 NSHostingView는 시스템 외관을 따르므로
        // 창의 appearance를 직접 정한다. nil이면 시스템을 따른다. 열 때마다 읽으므로 닫힌 사이 바뀐 값도 반영된다.
        let mode = AppearanceMode(rawValue: UserDefaults.standard.string(forKey: "appearance") ?? "") ?? .system
        switch mode {
        case .system: panel.appearance = nil
        case .light: panel.appearance = NSAppearance(named: .aqua)
        case .dark: panel.appearance = NSAppearance(named: .darkAqua)
        }
        let session = QuickEntrySession()
        self.session = session
        // 매번 새 NSHostingView: SwiftUI 뷰를 AppKit 창 안에 넣는 다리. 새로 만들어야 입력이 비어 있다.
        let root = QuickEntryView(onClose: { [weak self] in self?.close() }, session: session)
            .modelContainer(container)
        let hostingView = NSHostingView(rootView: root)
        panel.contentView = hostingView
        panel.setContentSize(hostingView.fittingSize)
        position(of: panel)
        // key로 만들고 앞으로. NSApp.activate는 부르지 않는다 (쓰던 앱이 앞에 남도록).
        panel.makeKeyAndOrderFront(nil)
    }

    /// 마우스가 있는 화면의 가로 가운데, 위에서 1/4 지점에 창의 위쪽을 맞춘다.
    private func position(of panel: QuickEntryPanel) {
        let mouse = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) })
                ?? NSScreen.main else { return }
        let visible = screen.visibleFrame
        let size = panel.frame.size
        // AppKit 좌표는 아래쪽이 0이라, "위에서 1/4"은 maxY에서 높이의 1/4을 뺀 곳이다.
        let top = visible.maxY - visible.height / 4
        panel.setFrameTopLeftPoint(NSPoint(x: visible.midX - size.width / 2, y: top))
    }

    /// 패널이 key를 잃었을 때(바깥 클릭, 다른 앱으로 전환) 닫는다.
    /// 단, 패널 안의 팝오버(날짜·그룹)가 열려 key를 가져간 경우는 닫지 않는다:
    /// 팝오버 창은 이 패널의 자식 창이라 parent가 이 패널이다.
    private func closeIfFocusLeft() {
        guard let panel, panel.isVisible else { return }
        let keyWindow = NSApp.keyWindow
        if keyWindow === panel || keyWindow?.parent === panel { return }
        close()
    }
}
