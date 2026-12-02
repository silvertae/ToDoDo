import SwiftUI

/// 날짜 값 글자. 누르면 팝오버가 열리고, 고르면 저장 후 닫힌다.
struct DateFieldButton: View {
    let title: String
    @Binding var date: Date?
    let today: Date
    let calendar: Calendar
    let display: (Date) -> String

    // @State: 이 뷰 안에서만 쓰는 값. 팝오버가 열렸는지 기억한다.
    @State private var isPresented = false

    var body: some View {
        Button {
            isPresented = true
        } label: {
            Text(date.map(display) ?? "없음")
                .font(Typography.sidebarItem)
                .foregroundStyle(date == nil ? Theme.subtle : Theme.ink)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title) 날짜 고르기")
        // .popover: 버튼 옆에 떠 있는 작은 창
        .popover(isPresented: $isPresented, arrowEdge: .bottom) {
            DateChoiceContent(
                currentDate: date, today: today, calendar: calendar,
                onPick: { picked in
                    // 무엇을 고르든 그날 0시로 맞춰 저장
                    date = DayNormalizer.startOfDay(picked, calendar: calendar)
                    isPresented = false
                },
                onClear: {
                    date = nil
                    isPresented = false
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

    var body: some View {
        VStack(alignment: .leading, spacing: Metrics.s12) {
            HStack(spacing: Metrics.s8) {
                ForEach(QuickDate.allCases, id: \.self) { quick in
                    Button(quick.label) {
                        onPick(quick.date(today: today, calendar: calendar))
                    }
                    .buttonStyle(.plain)
                    .font(Typography.sidebarItem)
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, Metrics.s12)
                    .padding(.vertical, Metrics.s4)
                    .background(Theme.sel, in: RoundedRectangle(cornerRadius: Metrics.radiusControl))
                }
                Spacer(minLength: 0)
                if currentDate != nil {
                    Button("지우기", action: onClear)
                        .buttonStyle(.plain)
                        .font(Typography.sidebarItem)
                        .foregroundStyle(Theme.subtle)
                }
            }
            // Binding(get:set:): 값을 읽고 쓸 때 실행할 코드를 직접 지정한 연결.
            // 날짜를 고르는 순간(같은 날을 다시 눌러도) onPick이 불린다.
            DatePicker(
                "",
                selection: Binding(
                    get: { currentDate ?? today },
                    set: { onPick($0) }
                ),
                displayedComponents: .date
            )
            .datePickerStyle(.graphical)
            .labelsHidden()
            .tint(Theme.accent)
        }
        .padding(Metrics.s12)
        .frame(width: 260)
        .background(Theme.pop)
        .overlay(RoundedRectangle(cornerRadius: Metrics.radiusCard).strokeBorder(Theme.line))
        .clipShape(RoundedRectangle(cornerRadius: Metrics.radiusCard))
        // 그림자는 팝오버에만 쓴다
        .shadow(color: .black.opacity(0.3), radius: 12, y: 4)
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
