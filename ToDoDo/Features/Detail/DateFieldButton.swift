import SwiftUI

/// 날짜 값 글자. 누르면 팝오버가 열리고, 고르면 저장 후 닫힌다.
/// isPresented를 넘기면 바깥(예: ⌘D 메뉴)에서도 열고 닫을 수 있다. 안 넘기면 스스로 기억한다.
struct DateFieldButton: View {
    let title: String
    @Binding var date: Date?
    let today: Date
    let calendar: Calendar
    let display: (Date) -> String
    /// 바깥에서 받은 "열림" 연결. nil이면 아래 내부 State를 쓴다.
    private let externalPresented: Binding<Bool>?
    /// 팝오버를 직접 닫았을 때(고르기·지우기·Esc) 불린다. 바깥을 눌러 닫힌 경우에는 불리지 않는다.
    let onDone: () -> Void

    // @State: 이 뷰 안에서만 쓰는 값. 바깥 연결이 없을 때 팝오버가 열렸는지 기억한다.
    @State private var internalPresented = false

    init(
        title: String,
        date: Binding<Date?>,
        today: Date,
        calendar: Calendar,
        display: @escaping (Date) -> String,
        isPresented: Binding<Bool>? = nil,
        onDone: @escaping () -> Void = {}
    ) {
        self.title = title
        // @Binding 속성은 init에서 _이름에 Binding 자체를 넣는다.
        _date = date
        self.today = today
        self.calendar = calendar
        self.display = display
        self.externalPresented = isPresented
        self.onDone = onDone
    }

    /// 실제로 쓰는 "열림" 연결: 바깥 것이 있으면 그것, 없으면 내부 State($로 Binding을 얻는다).
    private var isPresented: Binding<Bool> {
        externalPresented ?? $internalPresented
    }

    var body: some View {
        Button {
            isPresented.wrappedValue = true
        } label: {
            Text(date.map(display) ?? "없음")
                .font(Typography.sidebarItem)
                .foregroundStyle(date == nil ? Theme.subtle : Theme.ink)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title) 날짜 고르기")
        // .popover: 버튼 옆에 떠 있는 작은 창
        .popover(isPresented: isPresented, arrowEdge: .bottom) {
            DateChoiceContent(
                currentDate: date, today: today, calendar: calendar,
                onPick: { picked in
                    // 무엇을 고르든 그날 0시로 맞춰 저장
                    date = DayNormalizer.startOfDay(picked, calendar: calendar)
                    isPresented.wrappedValue = false
                    onDone()
                },
                onClear: {
                    date = nil
                    isPresented.wrappedValue = false
                    onDone()
                },
                onCancel: {
                    isPresented.wrappedValue = false
                    onDone()
                }
            )
        }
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
                    .buttonStyle(QuickChipStyle(textColor: Theme.ink))
                }
                Spacer(minLength: 0)
                if currentDate != nil {
                    Button("지우기", action: onClear)
                        .buttonStyle(QuickChipStyle(textColor: Theme.subtle))
                }
            }
            // 빠른 선택 줄과 달력을 나누는 얇은 선
            Rectangle()
                .fill(Theme.line)
                .frame(height: 1)
            // 직접 그린 월 달력. 칸을 누르거나 Return을 누르면 onPick이 불린다(같은 날을 다시 골라도).
            MonthCalendarView(
                selected: currentDate, today: today, calendar: calendar,
                initialCursor: previewCursor, previewHover: previewHover,
                onPick: onPick
            )
        }
        .padding(Metrics.s12)
        // .onExitCommand: macOS에서 Esc를 눌렀을 때 불린다.
        .onExitCommand(perform: onCancel)
        .frame(width: 260)
        .background(Theme.pop)
        .overlay(RoundedRectangle(cornerRadius: Metrics.radiusCard).strokeBorder(Theme.line))
        .clipShape(RoundedRectangle(cornerRadius: Metrics.radiusCard))
        // 그림자는 팝오버에만 쓴다. 토큰 문서에 그림자 값이 없어 시안(E-Combined.html)의
        // 팝오버 값(0 8 24, 검정 25%)을 그대로 옮겼다.
        .shadow(color: .black.opacity(0.25), radius: 12, y: 8)
    }
}

/// 빠른 선택 버튼 모양: 바탕 sel + 강한 테두리 line2, 모서리 8.
/// 다크에서는 sel이 팝오버 바탕과 같은 색이라 테두리가 경계를 만든다.
/// ButtonStyle: 버튼의 겉모양을 한곳에서 정하는 방법. configuration.label이 버튼 글자다.
private struct QuickChipStyle: ButtonStyle {
    let textColor: Color

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Typography.sidebarItem)
            .foregroundStyle(textColor)
            .padding(.horizontal, Metrics.s12)
            .padding(.vertical, Metrics.s4)
            // 누르고 있는 동안만 바탕을 line2로 진하게
            .background(
                configuration.isPressed ? Theme.line2 : Theme.sel,
                in: RoundedRectangle(cornerRadius: Metrics.radiusControl)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Metrics.radiusControl)
                    .strokeBorder(Theme.line2, lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: Metrics.radiusControl))
    }
}

#Preview("날짜 팝오버") {
    DateChoiceContent(
        currentDate: Date(), today: Date(), calendar: .current,
        onPick: { _ in }, onClear: {}
    )
    .padding(Metrics.s24)
    .background(Theme.panel)
    .preferredColorScheme(.dark)
}

/// 프리뷰용 고정 날짜
private func previewDate(_ d: Int) -> Date {
    Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: d)) ?? Date()
}

/// 네 상태를 한 화면에: 오늘 3일, 고른 날 9일, 커서 17일, 마우스 22일
private func stateShowcase() -> some View {
    DateChoiceContent(
        currentDate: previewDate(9), today: previewDate(3), calendar: .current,
        onPick: { _ in }, onClear: {},
        previewCursor: previewDate(17), previewHover: previewDate(22)
    )
    .padding(Metrics.s24)
    .background(Theme.panel)
}

#Preview("상태 모음 · 다크") {
    stateShowcase().preferredColorScheme(.dark)
}

#Preview("상태 모음 · 라이트") {
    stateShowcase().preferredColorScheme(.light)
}
