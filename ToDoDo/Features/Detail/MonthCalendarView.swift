import SwiftUI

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
            monthButton(systemImage: "chevron.left", label: "이전 달", by: -1)
            Spacer()
            Text(MonthGrid.title(month: visibleMonth, calendar: cal))
                .font(Typography.sidebarItemSelected)
                .foregroundStyle(Theme.ink)
                .monospacedDigit()
            Spacer()
            monthButton(systemImage: "chevron.right", label: "다음 달", by: 1)
        }
    }

    /// 보이는 달만 넘긴다. 커서는 그대로 둔다.
    private func monthButton(systemImage: String, label: String, by months: Int) -> some View {
        Button {
            visibleMonth = MonthGrid.addMonths(months, to: visibleMonth, calendar: cal)
        } label: {
            Image(systemName: systemImage)
                .font(Typography.caption)
                .foregroundStyle(Theme.muted)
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
                    // 지난 날 숫자(subtle)와 헷갈리지 않게 한 단계 진한 muted
                    .foregroundStyle(Theme.muted)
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
                    Color.clear.frame(width: Metrics.s32, height: Metrics.s32)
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

/// 날짜 칸 하나 (32×32).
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

    /// 칸 모양 하나 (모서리 8)
    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: Metrics.radiusControl) }

    // 32칸 안을 두 겹으로 나눈다.
    // 안쪽 24: 고른 날 채움·마우스 채움·오늘 테두리. 바깥 32: 키보드 커서 테두리.
    // 두 겹 사이에 틈이 있어서, 상태가 겹쳐도(커서+고른 날 등) 서로 가리지 않는다.
    var body: some View {
        Button(action: onTap) {
            Text("\(number)")
                .font(numberFont)
                .monospacedDigit()
                .foregroundStyle(textColor)
                .frame(width: Metrics.s24, height: Metrics.s24)
                .background(fill, in: shape)
                .overlay { todayRing }
                .frame(width: Metrics.s32, height: Metrics.s32)
                .overlay {
                    if isCursor {
                        // strokeBorder: 칸 안쪽으로 테두리를 그린다 (목록의 선택된 줄과 같은 표시)
                        shape.strokeBorder(Theme.focusRing, lineWidth: 2)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // .onHover: 마우스가 올라오면 true, 나가면 false
        .onHover { isHovering = $0 }
        .accessibilityLabel("\(number)일")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    /// 오늘 표시: 보통 칸에선 라벤더 테두리, 고른 날(라벤더 채움) 위에선 흰 안쪽 테두리
    @ViewBuilder private var todayRing: some View {
        if isToday && isSelected {
            // .padding으로 2pt 안쪽에 그려 채움 가장자리와 띄운다.
            RoundedRectangle(cornerRadius: Metrics.radiusSidebarItem)
                .strokeBorder(Theme.onAccent, lineWidth: 1)
                .padding(2)
        } else if isToday {
            shape.strokeBorder(Theme.accent, lineWidth: 1.5)
        }
    }

    /// 지난 날만 보통 무게, 나머지는 한 단계 굵게(500) 해서 숫자를 또렷하게 한다.
    private var numberFont: Font {
        isPast && !isToday && !isSelected ? Typography.sidebarItem : Typography.sidebarItemSelected
    }

    private var textColor: Color {
        if isSelected { return Theme.onAccent }
        if isToday { return Theme.accent }
        if isPast { return Theme.subtle }
        return Theme.ink
    }

    private var fill: Color {
        if isSelected { return isHovering ? Theme.accentHover : Theme.accent }
        // 다크에서 sel은 팝오버 바탕(pop)과 같은 색이라 보이지 않는다. 강한 테두리 색(line2)을 바탕으로 쓴다.
        if isHovering { return Theme.line2 }
        return .clear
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
        .frame(width: 236)
        .padding(Metrics.s12)
        .background(Theme.pop)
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
        ("마우스+고름", true, false, false, true),
    ]
    return HStack(spacing: Metrics.s8) {
        ForEach(cases.indices, id: \.self) { i in
            let c = cases[i]
            VStack(spacing: Metrics.s4) {
                DayCell(
                    number: 17, isSelected: c.1, isToday: c.2, isPast: false,
                    isCursor: c.3, isHoveringAtStart: c.4, onTap: {}
                )
                .frame(width: 34)
                Text(c.0).font(Typography.caption).foregroundStyle(Theme.subtle).fixedSize()
            }
        }
    }
    .padding(Metrics.s12)
    .background(Theme.pop)
}

#Preview("상태 견본 · 다크") {
    stateSampler().preferredColorScheme(.dark)
}

#Preview("상태 견본 · 라이트") {
    stateSampler().preferredColorScheme(.light)
}
