import SwiftUI
import AppKit

/// 날짜 팝오버 안의 월 달력. 칸 배치·커서 이동 규칙은 Logic/MonthGrid가 정하고, 이 뷰는 그리기만 한다.
/// 마우스로 칸을 누르거나, 방향키로 커서를 옮기고 Return으로 고른다.
struct MonthCalendarView: View {
    let selected: Date?
    let today: Date
    /// 앱이 넘겨준 캘린더 (시간대 그대로). 계산에는 일요일 시작 복사본(cal)을 쓴다.
    let calendar: Calendar
    let onPick: (Date) -> Void
    /// 프리뷰 전용: 마우스가 올라가 있는 것처럼 그릴 날. 앱에서는 늘 nil.
    let previewHover: Date?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// 키보드 커서가 있는 날 (그날 0시)
    @State private var cursor: Date
    /// 지금 보이는 달 (그달 1일 0시)
    @State private var visibleMonth: Date
    /// 달력이 키보드 포커스를 가졌는지
    @FocusState private var isFocused: Bool

    /// initialCursor·previewHover는 프리뷰에서 상태를 고정해 보려고 둔 값이다. 앱에서는 넘기지 않는다.
    init(
        selected: Date?, today: Date, calendar: Calendar,
        initialCursor: Date? = nil, previewHover: Date? = nil,
        onPick: @escaping (Date) -> Void
    ) {
        self.selected = selected
        self.today = today
        self.calendar = calendar
        self.onPick = onPick
        // @State의 처음 값을 init에서 정할 때는 _이름 = State(initialValue:) 형태로 쓴다.
        let cal = MonthGrid.sundayFirst(calendar)
        self.previewHover = previewHover.map { cal.startOfDay(for: $0) }
        let start = cal.startOfDay(for: initialCursor ?? selected ?? today)
        _cursor = State(initialValue: start)
        _visibleMonth = State(initialValue: MonthGrid.startOfMonth(start, calendar: cal))
    }

    /// 한 주가 일요일부터인 계산용 캘린더
    private var cal: Calendar { MonthGrid.sundayFirst(calendar) }

    // GridItem(.flexible()) 7개 = 폭을 7등분한 열 7개
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)

    var body: some View {
        VStack(spacing: Metrics.s8) {
            header
            weekdayRow
            dayGrid
                // .id가 바뀌면 SwiftUI는 다른 뷰로 보고 갈아 끼운다. 그때 겹쳐 사라지는(opacity) 전환을 쓴다.
                .id(visibleMonth)
                .transition(.opacity)
        }
        .animation(Motion.standard(reduceMotion: reduceMotion), value: visibleMonth)
        // 달력 전체가 키 입력을 받을 수 있게 한다.
        .focusable()
        .focused($isFocused)
        // 시스템 파란 포커스 링은 그리지 않는다. 커서 칸의 테두리가 그 역할을 한다.
        .focusEffectDisabled()
        // onKeyPress: 포커스가 달력에 있을 때만 불린다. .handled는 키를 여기서 소비한다.
        .onKeyPress(.leftArrow) { moveCursor(.left) }
        .onKeyPress(.rightArrow) { moveCursor(.right) }
        .onKeyPress(.upArrow) { moveCursor(.up) }
        .onKeyPress(.downArrow) { moveCursor(.down) }
        .onKeyPress(.return) {
            onPick(cursor)
            return .handled
        }
        // 팝오버가 열리면 바로 방향키가 먹도록 포커스를 가져온다.
        .onAppear { isFocused = true }
    }

    // MARK: - 머리줄

    private var header: some View {
        HStack {
            monthButton(systemImage: "arrow.left", label: "이전 달", by: -1)
            Spacer()
            Text(MonthGrid.title(month: visibleMonth, calendar: cal))
                .font(CalendarStyle.titleFont)
                .foregroundStyle(CalendarStyle.title)
                .monospacedDigit()
            Spacer()
            monthButton(systemImage: "arrow.right", label: "다음 달", by: 1)
        }
    }

    /// 달을 넘기면 커서도 새 달의 같은 날로 옮긴다(없는 날이면 그달 마지막 날).
    /// 커서가 늘 보이는 달 안에 있으므로 Return은 화면에 보이는 날만 고른다.
    private func monthButton(systemImage: String, label: String, by months: Int) -> some View {
        Button {
            cursor = MonthGrid.cursorMovingMonths(months, from: cursor, calendar: cal)
            // 보이는 달은 커서의 달로 맞춘다. visibleMonth가 바뀌니 페이드 전환은 그대로 일어난다.
            visibleMonth = MonthGrid.startOfMonth(cursor, calendar: cal)
        } label: {
            Image(systemName: systemImage)
                .font(CalendarStyle.arrowFont)
                .foregroundStyle(CalendarStyle.title)
                .frame(width: Metrics.s24, height: Metrics.s24)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    // MARK: - 요일 줄

    private var weekdayRow: some View {
        LazyVGrid(columns: columns, spacing: 0) {
            ForEach(MonthGrid.weekdayLabels, id: \.self) { label in
                Text(label)
                    .font(Typography.caption)
                    .foregroundStyle(CalendarStyle.weekday)
                    .frame(height: 20)
            }
        }
    }

    // MARK: - 날짜 칸

    private var dayGrid: some View {
        let cells = MonthGrid.cells(month: visibleMonth, calendar: cal)
        let todayStart = cal.startOfDay(for: today)
        return LazyVGrid(columns: columns, spacing: 0) {
            // 42칸은 순서가 고정이라 인덱스를 id로 쓴다.
            ForEach(cells.indices, id: \.self) { index in
                if let date = cells[index] {
                    DayCell(
                        number: cal.component(.day, from: date),
                        isSelected: selected.map { cal.isDate($0, inSameDayAs: date) } ?? false,
                        isToday: date == todayStart,
                        isPast: date < todayStart,
                        isCursor: date == cursor,
                        isHoveringAtStart: date == previewHover
                    ) {
                        cursor = date
                        onPick(date)
                    }
                } else {
                    // 그달이 아닌 칸은 같은 크기의 빈 자리
                    Color.clear.frame(height: CalendarStyle.rowHeight)
                }
            }
        }
    }

    // MARK: - 키보드

    /// 커서를 옮기고, 커서가 보이는 달을 벗어나면 보이는 달을 커서의 달로 바꾼다.
    private func moveCursor(_ move: CalendarMove) -> KeyPress.Result {
        cursor = MonthGrid.move(cursor, move, calendar: cal)
        let cursorMonth = MonthGrid.startOfMonth(cursor, calendar: cal)
        if cursorMonth != visibleMonth {
            visibleMonth = cursorMonth
        }
        return .handled
    }
}

/// 날짜 칸 하나 (열 폭 × 34). 모든 표시는 동그라미 하나의 언어로 한다.
private struct DayCell: View {
    let number: Int
    let isSelected: Bool
    let isToday: Bool
    let isPast: Bool
    let isCursor: Bool
    let onTap: () -> Void

    /// 마우스가 칸 위에 있는지
    @State private var isHovering: Bool

    init(
        number: Int, isSelected: Bool, isToday: Bool, isPast: Bool, isCursor: Bool,
        isHoveringAtStart: Bool = false, onTap: @escaping () -> Void
    ) {
        self.number = number
        self.isSelected = isSelected
        self.isToday = isToday
        self.isPast = isPast
        self.isCursor = isCursor
        self.onTap = onTap
        _isHovering = State(initialValue: isHoveringAtStart)
    }

    private let circle = CalendarStyle.circleSize

    // ZStack: 아래에서 위로 겹쳐 그린다.
    // 마우스 옅은 원 → 고른 날 밝은 원 → 커서 링(원보다 조금 큼) → 숫자 → 오늘 점.
    // 링이 원 바깥에 있어서 커서와 고른 날이 겹쳐도 서로 가리지 않는다.
    var body: some View {
        Button(action: onTap) {
            ZStack {
                if isHovering && !isSelected {
                    Circle().fill(CalendarStyle.hoverFill)
                        .frame(width: circle, height: circle)
                }
                if isSelected {
                    Circle().fill(CalendarStyle.selectedFill)
                        .frame(width: circle, height: circle)
                        .shadow(color: CalendarStyle.selectedShadow, radius: 4, y: 2)
                }
                if isCursor {
                    // strokeBorder: 원 안쪽으로 테두리를 그린다
                    Circle().strokeBorder(CalendarStyle.cursorRing, lineWidth: 1.5)
                        .frame(width: circle + 3, height: circle + 3)
                }
                Text("\(number)")
                    .font(isSelected || isToday ? CalendarStyle.numberStrongFont : CalendarStyle.numberFont)
                    .monospacedDigit()
                    .foregroundStyle(textColor)
                if isToday {
                    // 오늘: 숫자 아래 작은 점. 고른 날 원 안에서도 보인다.
                    Circle().fill(isSelected ? CalendarStyle.selectedText : CalendarStyle.today)
                        .frame(width: 4, height: 4)
                        .offset(y: 11.5)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: CalendarStyle.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // .onHover: 마우스가 올라오면 true, 나가면 false
        .onHover { isHovering = $0 }
        .accessibilityLabel(isToday ? "\(number)일, 오늘" : "\(number)일")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var textColor: Color {
        if isSelected { return CalendarStyle.selectedText }
        if isToday { return CalendarStyle.today }
        if isPast { return CalendarStyle.past }
        return CalendarStyle.number
    }
}

// MARK: - 프리뷰

/// 프리뷰용 고정 날짜 (앱 캘린더 기준 그날 0시)
private func previewDay(_ y: Int, _ m: Int, _ d: Int) -> Date {
    Calendar.current.date(from: DateComponents(year: y, month: m, day: d)) ?? Date()
}

/// 프리뷰 공통 틀: 팝오버와 같은 바탕·폭
private func calendarPreview(selected: Date?, today: Date) -> some View {
    MonthCalendarView(selected: selected, today: today, calendar: .current, onPick: { _ in })
        .frame(width: 228)
        .padding(Metrics.s16)
        .background(CalendarStyle.cardFill)
}

#Preview("고른 날 있음 · 다크") {
    calendarPreview(selected: previewDay(2026, 12, 9), today: previewDay(2026, 12, 3))
        .preferredColorScheme(.dark)
}

#Preview("날짜 없음 · 라이트") {
    calendarPreview(selected: nil, today: previewDay(2026, 12, 3))
        .preferredColorScheme(.light)
}

#Preview("6줄 달(2026-08) · 다크") {
    calendarPreview(selected: previewDay(2026, 8, 15), today: previewDay(2026, 12, 3))
        .preferredColorScheme(.dark)
}

/// 상태가 겹치는 경우를 한 줄로 늘어놓은 견본 (기준: 오늘·고른 날·커서·마우스 올림)
private func stateSampler() -> some View {
    let cases: [(String, Bool, Bool, Bool, Bool)] = [
        // (이름, 고른 날, 오늘, 커서, 마우스)
        ("보통", false, false, false, false),
        ("오늘", false, true, false, false),
        ("고름", true, false, false, false),
        ("커서", false, false, true, false),
        ("마우스", false, false, false, true),
        ("오늘+고름", true, true, false, false),
        ("커서+고름", true, false, true, false),
        ("커서+오늘", false, true, true, false),
        ("오늘+고름+커서", true, true, true, false),
        ("지난 날", false, false, false, false),
        ("마우스+고름", true, false, false, true),
    ]
    return HStack(spacing: Metrics.s8) {
        ForEach(cases.indices, id: \.self) { i in
            let c = cases[i]
            VStack(spacing: Metrics.s4) {
                DayCell(
                    number: 17, isSelected: c.1, isToday: c.2, isPast: c.0 == "지난 날",
                    isCursor: c.3, isHoveringAtStart: c.4, onTap: {}
                )
                .frame(width: 36)
                Text(c.0).font(Typography.caption).foregroundStyle(CalendarStyle.weekday).fixedSize()
            }
        }
    }
    .padding(Metrics.s12)
    .background(CalendarStyle.cardFill)
}

#Preview("상태 견본 · 다크") {
    stateSampler().preferredColorScheme(.dark)
}

#Preview("상태 견본 · 라이트") {
    stateSampler().preferredColorScheme(.light)
}

// MARK: - 달력 전용 색·크기

/// 날짜 달력(팝오버) 전용 스타일. 사용자 시안(라이트: 회색빛 카드·흰 원, 다크: 남색 유리 카드·연보라 원)을 따른다.
/// 이 달력만 라벤더 단일 강조색 규칙의 예외다 (사용자 결정 2026-12-03, docs/design-tokens.md "날짜 달력 예외").
/// 값은 모두 여기 한 곳에 모은다.
enum CalendarStyle {
    // 크기
    static let circleSize: CGFloat = 28
    static let rowHeight: CGFloat = 34
    static let titleFont = Font.system(size: 15, weight: .semibold)
    static let arrowFont = Font.system(size: 13, weight: .medium)
    static let numberFont = Font.system(size: 15, weight: .regular)
    static let numberStrongFont = Font.system(size: 15, weight: .semibold)

    // 카드 바탕 (팝오버 바탕 전체를 이 색으로 채운다)
    static let card = Color(light: 0xEEEDF1, dark: 0x252A39)
    /// 위쪽이 살짝 밝은 카드 그라데이션
    static let cardTop = Color(light: 0xF4F3F6, dark: 0x2F3445)
    static var cardFill: LinearGradient {
        LinearGradient(colors: [cardTop, card], startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.35))
    }

    // 글자
    static let title = Color(light: 0x0B1A2A, dark: 0xFFFFFF)
    static let weekday = Color(light: 0x5B6B78, dark: 0x9EA3B2)
    static let number = Color(light: 0x0B1A2A, dark: 0xF4F5F8)
    static let past = Color(light: 0x7C8691, dark: 0x7B8193)
    static let today = Color(light: 0x5E6AD2, dark: 0xB7A9F7)

    // 동그라미 상태
    static let selectedFill = LinearGradient(
        colors: [Color(light: 0xFFFFFF, dark: 0xF8F6FD), Color(light: 0xFFFFFF, dark: 0xD9CDF2)],
        startPoint: .top, endPoint: .bottom
    )
    static let selectedText = Color(light: 0x0B1A2A, dark: 0x2B2150)
    static let selectedShadow = dynamic(light: 0x1E2A44, lightAlpha: 0.18, dark: 0x000000, darkAlpha: 0.45)
    static let cursorRing = dynamic(light: 0x0B1A2A, lightAlpha: 0.5, dark: 0xFFFFFF, darkAlpha: 0.4)
    static let hoverFill = dynamic(light: 0x0B1A2A, lightAlpha: 0.06, dark: 0xFFFFFF, darkAlpha: 0.08)

    // 빠른 버튼 (오늘·내일·지우기)
    static let chipFill = dynamic(light: 0xFFFFFF, lightAlpha: 0.65, dark: 0xFFFFFF, darkAlpha: 0.07)
    static let chipPressed = dynamic(light: 0xFFFFFF, lightAlpha: 1, dark: 0xFFFFFF, darkAlpha: 0.14)

    /// 아래 가장자리 번짐 세 점 (왼쪽→오른쪽). 라이트: 노랑·민트·분홍, 다크: 노랑·민트·보라.
    static let glowColors: [Color] = [
        dynamic(light: 0xF4E7B0, lightAlpha: 0.6, dark: 0xC8C47E, darkAlpha: 0.4),
        dynamic(light: 0xBDEBDD, lightAlpha: 0.6, dark: 0x3FA79A, darkAlpha: 0.45),
        dynamic(light: 0xF2C4E6, lightAlpha: 0.6, dark: 0xA46BE0, darkAlpha: 0.6),
    ]

    /// 라이트/다크마다 불투명도가 다른 색 (Theme의 Color(light:dark:)는 불투명도가 하나뿐이라 따로 둔다)
    private static func dynamic(light: UInt32, lightAlpha: Double, dark: UInt32, darkAlpha: Double) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            return isDark ? NSColor(hex: dark, alpha: darkAlpha) : NSColor(hex: light, alpha: lightAlpha)
        })
    }
}

/// 카드 아래 가장자리의 파스텔 번짐. 흐린 타원 세 개를 아래 끝에 반쯤 걸쳐 놓는다.
struct CalendarGlow: View {
    var body: some View {
        // GeometryReader: 놓인 자리의 크기를 받아 타원 위치를 폭에 맞춘다.
        GeometryReader { geo in
            let w = geo.size.width
            ZStack {
                ForEach(CalendarStyle.glowColors.indices, id: \.self) { i in
                    let x = [0.12, 0.5, 0.88][i]
                    Ellipse()
                        .fill(CalendarStyle.glowColors[i])
                        .frame(width: w * 0.5, height: 52)
                        .blur(radius: 18)
                        .position(x: w * x, y: geo.size.height + 6)
                }
            }
        }
        .allowsHitTesting(false)
        .clipped()
    }
}
