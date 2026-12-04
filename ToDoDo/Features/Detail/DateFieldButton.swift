import SwiftUI

/// 날짜 값 글자. 누르면 팝오버가 열리고, 고르면 저장 후 닫힌다.
/// isPresented를 넘기면 바깥(예: ⌘D 메뉴)에서도 열고 닫을 수 있다. 안 넘기면 스스로 기억한다.
struct DateFieldButton: View {
    let title: String
    @Binding var date: Date?
    let today: Date
    let calendar: Calendar
    let display: (Date) -> String
    private let isSomeday: Binding<Bool>?
    /// 바깥에서 받은 "열림" 연결. nil이면 아래 내부 State를 쓴다.
    private let externalPresented: Binding<Bool>?
    /// 팝오버를 직접 닫았을 때(고르기·지우기·Esc) 불린다. 바깥을 눌러 닫힌 경우에는 불리지 않는다.
    let onDone: () -> Void
    let onChange: () -> Void

    // @State: 이 뷰 안에서만 쓰는 값. 바깥 연결이 없을 때 팝오버가 열렸는지 기억한다.
    @State private var internalPresented = false

    init(
        title: String,
        date: Binding<Date?>,
        today: Date,
        calendar: Calendar,
        display: @escaping (Date) -> String,
        isPresented: Binding<Bool>? = nil,
        isSomeday: Binding<Bool>? = nil,
        onChange: @escaping () -> Void = {},
        onDone: @escaping () -> Void = {}
    ) {
        self.title = title
        // @Binding 속성은 init에서 _이름에 Binding 자체를 넣는다.
        _date = date
        self.today = today
        self.calendar = calendar
        self.display = display
        self.externalPresented = isPresented
        self.isSomeday = isSomeday
        self.onChange = onChange
        self.onDone = onDone
    }

    /// 실제로 쓰는 "열림" 연결: 바깥 것이 있으면 그것, 없으면 내부 State($로 Binding을 얻는다).
    private var isPresented: Binding<Bool> {
        externalPresented ?? $internalPresented
    }

    private var displayValue: String {
        if isSomeday?.wrappedValue == true { return "언젠가는" }
        return date.map(display) ?? "없음"
    }

    var body: some View {
        Button {
            isPresented.wrappedValue = true
        } label: {
            Text(displayValue)
                .font(Typography.sidebarItem)
                .foregroundStyle(date == nil && isSomeday?.wrappedValue != true ? Theme.subtle : Theme.ink)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title) 날짜 고르기")
        .accessibilityValue(displayValue)
        // .popover: 버튼 옆에 떠 있는 작은 창
        .popover(isPresented: isPresented, arrowEdge: .bottom) {
            DateChoiceContent(
                currentDate: date, today: today, calendar: calendar,
                onPick: { updateDate(DayNormalizer.startOfDay($0, calendar: calendar)) },
                onClear: { updateDate(nil) },
                onCancel: finish,
                onSomeday: isSomeday == nil ? nil : { updateDate(nil, someday: true) },
                isSomeday: isSomeday?.wrappedValue == true
            )
            // 팝오버 바탕(화살표 포함) 전체를 달력 카드 색으로 칠한다. 팝오버 자체가 카드가 되어 이중 카드가 생기지 않는다.
            .presentationBackground { CalendarStyle.cardFill }
        }
    }

    private func updateDate(_ newDate: Date?, someday: Bool = false) {
        date = newDate
        isSomeday?.wrappedValue = someday
        onChange()
        finish()
    }

    private func finish() {
        isPresented.wrappedValue = false
        onDone()
    }
}

/// 팝오버 안쪽: 빠른 선택, 달력, 지우기.
struct DateChoiceContent: View {
    let currentDate: Date?
    let today: Date
    let calendar: Calendar
    let onPick: (Date) -> Void
    let onClear: () -> Void
    /// Esc로 닫을 때
    var onCancel: () -> Void = {}
    var onSomeday: (() -> Void)? = nil
    var isSomeday = false
    /// 프리뷰 전용: 커서·마우스 올림을 고정해 그릴 날. 앱에서는 nil.
    var previewCursor: Date? = nil
    var previewHover: Date? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: Metrics.s12) {
            HStack(spacing: Metrics.s8) {
                ForEach(QuickDate.allCases, id: \.self) { quick in
                    Button(quick.label) {
                        onPick(quick.date(today: today, calendar: calendar))
                    }
                    .buttonStyle(QuickChipStyle(textColor: CalendarStyle.number))
                }
                Spacer(minLength: 0)
                if currentDate != nil || isSomeday {
                    Button("지우기", action: onClear)
                        .buttonStyle(QuickChipStyle(textColor: CalendarStyle.weekday))
                }
            }
            // 직접 그린 월 달력. 칸을 누르거나 Return을 누르면 onPick이 불린다(같은 날을 다시 골라도).
            MonthCalendarView(
                selected: currentDate, today: today, calendar: calendar,
                initialCursor: previewCursor, previewHover: previewHover,
                onPick: onPick
            )
            if let onSomeday {
                Button("언젠가는…", action: onSomeday)
                    .buttonStyle(QuickChipStyle(textColor: CalendarStyle.number))
                    .accessibilityAddTraits(isSomeday ? .isSelected : [])
            }
        }
        .padding(.horizontal, Metrics.s16)
        .padding(.top, Metrics.s16)
        .padding(.bottom, Metrics.s8)
        // .onExitCommand: macOS에서 Esc를 눌렀을 때 불린다.
        .onExitCommand(perform: onCancel)
        .frame(width: 260)
        // 카드 바탕은 팝오버(presentationBackground)가 칠하고, 여기서는 아래 가장자리 번짐만 얹는다.
        .background { CalendarGlow() }
    }
}

/// 빠른 선택 버튼 모양: 테두리 없는 둥근 알약, 반투명 흰 바탕. 누르는 동안 더 밝게.
/// ButtonStyle: 버튼의 겉모양을 한곳에서 정하는 방법. configuration.label이 버튼 글자다.
private struct QuickChipStyle: ButtonStyle {
    let textColor: Color

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Typography.sidebarItem)
            .foregroundStyle(textColor)
            .padding(.horizontal, Metrics.s12)
            .padding(.vertical, Metrics.s4)
            .background(
                configuration.isPressed ? CalendarStyle.chipPressed : CalendarStyle.chipFill,
                in: Capsule()
            )
            .contentShape(Capsule())
    }
}

/// 프리뷰용 팝오버 흉내: 팝오버가 칠해 줄 카드 바탕과 둥근 모서리를 대신 그린다.
private func popoverStandIn(_ content: some View) -> some View {
    content
        .background(CalendarStyle.cardFill)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .shadow(color: .black.opacity(0.2), radius: 16, y: 10)
        .padding(Metrics.s32)
        .background(Theme.panel)
}

#Preview("날짜 팝오버") {
    popoverStandIn(DateChoiceContent(
        currentDate: Date(), today: Date(), calendar: .current,
        onPick: { _ in }, onClear: {}
    ))
    .preferredColorScheme(.dark)
}

/// 프리뷰용 고정 날짜
private func previewDate(_ d: Int) -> Date {
    Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: d)) ?? Date()
}

/// 네 상태를 한 화면에: 오늘 3일, 고른 날 9일, 커서 17일, 마우스 22일
private func stateShowcase() -> some View {
    popoverStandIn(DateChoiceContent(
        currentDate: previewDate(9), today: previewDate(3), calendar: .current,
        onPick: { _ in }, onClear: {},
        previewCursor: previewDate(17), previewHover: previewDate(22)
    ))
}

#Preview("상태 모음 · 다크") {
    stateShowcase().preferredColorScheme(.dark)
}

#Preview("상태 모음 · 라이트") {
    stateShowcase().preferredColorScheme(.light)
}
