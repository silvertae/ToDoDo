import SwiftUI

/// 다가오는 일의 월 달력. 날짜를 누르면 그날 일정이 열리고 한 번 더 누르면 전체 일정으로 돌아간다.
struct UpcomingCalendarView: View {
    let today: Date
    let calendar: Calendar
    let countsByDay: [Date: Int]
    @Binding var selectedDay: Date?

    @State private var browsedMonth: Date?

    private let columns = Array(repeating: GridItem(.flexible(), spacing: Metrics.s4), count: 7)
    private var todayStart: Date { calendar.startOfDay(for: today) }
    private var currentMonth: Date { MonthGrid.startOfMonth(today, calendar: calendar) }
    private var visibleMonth: Date { max(browsedMonth ?? currentMonth, currentMonth) }

    var body: some View {
        let cells = MonthGrid.cells(month: visibleMonth, calendar: MonthGrid.sundayFirst(calendar))
        VStack(alignment: .leading, spacing: Metrics.s8) {
            header
            LazyVGrid(columns: columns, spacing: Metrics.s4) {
                ForEach(MonthGrid.weekdayLabels, id: \.self) { label in
                    Text(label)
                        .font(Typography.caption)
                        .foregroundStyle(Theme.subtle)
                        .accessibilityHidden(true)
                }
                ForEach(cells.indices, id: \.self) { index in
                    if let day = cells[index] {
                        dayButton(day)
                    } else {
                        Color.clear.frame(height: Metrics.s32)
                    }
                }
            }
        }
        .padding(Metrics.s12)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: Metrics.radiusCard))
        .overlay(RoundedRectangle(cornerRadius: Metrics.radiusCard).strokeBorder(Theme.line))
        .onChange(of: selectedDay, initial: true) {
            if let selectedDay { browsedMonth = MonthGrid.startOfMonth(selectedDay, calendar: calendar) }
        }
        .onChange(of: todayStart) {
            if let selectedDay, calendar.startOfDay(for: selectedDay) <= todayStart {
                self.selectedDay = nil
            }
        }
    }

    private var header: some View {
        HStack(spacing: Metrics.s8) {
            Text(MonthGrid.title(month: visibleMonth, calendar: calendar))
                .font(Typography.taskTitle.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: Metrics.s4)
            if selectedDay != nil {
                Button("전체 일정") { selectedDay = nil }
                    .font(Typography.caption)
                    .foregroundStyle(Theme.muted)
                    .buttonStyle(.plain)
            }
            monthButton("chevron.left", label: "이전 달", by: -1, isEnabled: currentMonth < visibleMonth)
            monthButton("chevron.right", label: "다음 달", by: 1, isEnabled: true)
        }
    }

    private func monthButton(_ symbol: String, label: String, by months: Int, isEnabled: Bool) -> some View {
        Button {
            browsedMonth = MonthGrid.cursorMovingMonths(months, from: visibleMonth, calendar: calendar)
            selectedDay = nil
        } label: {
            Image(systemName: symbol)
                .font(Typography.caption.weight(.semibold))
                .foregroundStyle(isEnabled ? Theme.muted : Theme.off)
                .frame(width: Metrics.s24, height: Metrics.s24)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .disabled(!isEnabled)
    }

    private func dayButton(_ day: Date) -> some View {
        let count = countsByDay[day, default: 0]
        let isToday = day == todayStart
        let isSelected = selectedDay.map { calendar.isDate($0, inSameDayAs: day) } ?? false
        let dateLabel = day.formatted(Date.VerbatimFormatStyle(
            format: "\(year: .defaultDigits)년 \(month: .defaultDigits)월 \(day: .defaultDigits)일 \(weekday: .wide)",
            locale: Locale(identifier: "ko_KR"), timeZone: calendar.timeZone, calendar: calendar
        ))
        let foreground: Color
        if isSelected {
            foreground = Theme.onAccent
        } else if isToday {
            foreground = Theme.accent
        } else if day < todayStart {
            foreground = Theme.subtle
        } else {
            foreground = Theme.ink
        }

        return Button {
            selectedDay = isSelected ? nil : day
        } label: {
            VStack(spacing: Metrics.s4) {
                Text("\(calendar.component(.day, from: day))")
                    .font(Typography.sidebarItem.weight(isSelected || isToday ? .medium : .regular))
                    .monospacedDigit()
                    .foregroundStyle(foreground)
                Circle()
                    .fill(isSelected ? Theme.onAccent : Theme.accent)
                    .frame(width: Metrics.s4, height: Metrics.s4)
                    .opacity(count > 0 ? 1 : 0)
            }
            .frame(maxWidth: .infinity)
            .frame(height: Metrics.s32)
            .background(isSelected ? Theme.accent : Color.clear, in: RoundedRectangle(cornerRadius: Metrics.radiusControl))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(day <= todayStart)
        .accessibilityLabel(isToday ? "오늘, \(dateLabel)" : dateLabel)
        .accessibilityValue(count == 0 ? "일정 없음" : "일정 \(count)개")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .help(count == 0 ? dateLabel : "\(dateLabel) · 일정 \(count)개")
    }
}

struct UpcomingMonthDisclosure: View {
    let month: UpcomingAgenda.Month
    let calendar: Calendar
    @Binding var isExpanded: Bool

    var body: some View {
        let title = MonthGrid.title(month: month.date, calendar: calendar)
        let count = month.days.reduce(0) { $0 + $1.entries.count }
        Button {
            isExpanded.toggle()
        } label: {
            HStack(spacing: Metrics.s8) {
                Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                    .font(Typography.caption.weight(.medium))
                    .foregroundStyle(Theme.subtle)
                    .frame(width: Metrics.s12)
                Text(title)
                    .font(Typography.sidebarItem.weight(.medium))
                    .foregroundStyle(Theme.ink)
                Spacer(minLength: Metrics.s8)
                Text("\(count)개 일정")
                    .font(Typography.caption)
                    .foregroundStyle(Theme.subtle)
            }
            .padding(.horizontal, Metrics.s16)
            .padding(.vertical, Metrics.s12)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: Metrics.radiusCard))
            .overlay(RoundedRectangle(cornerRadius: Metrics.radiusCard).strokeBorder(Theme.line))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title), 일정 \(count)개")
        .accessibilityValue(isExpanded ? "펼침" : "접힘")
    }
}

private struct UpcomingCalendarPreview: View {
    @State private var selectedDay: Date?
    private let calendar = Calendar(identifier: .gregorian)

    var body: some View {
        let today = calendar.date(from: DateComponents(year: 2026, month: 12, day: 4)) ?? .now
        let dates = [5, 7, 13, 21].compactMap { calendar.date(byAdding: .day, value: $0, to: today) }
        let counts = Dictionary(uniqueKeysWithValues: dates.enumerated().map { ($0.element, $0.offset + 1) })
        UpcomingCalendarView(today: today, calendar: calendar, countsByDay: counts, selectedDay: $selectedDay)
            .padding(Metrics.s24)
            .frame(width: 360)
            .background(Theme.bg)
    }
}

#Preview("다가오는 일 달력 · 라이트") {
    UpcomingCalendarPreview().preferredColorScheme(.light)
}

#Preview("다가오는 일 달력 · 다크") {
    UpcomingCalendarPreview().preferredColorScheme(.dark)
}
