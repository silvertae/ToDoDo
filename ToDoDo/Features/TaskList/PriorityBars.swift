import SwiftUI

/// 중요도 막대 3개. 켜진 막대 수 = 중요도. "없음"이면 자리만 차지하고 보이지 않는다.
struct PriorityBars: View {
    let priority: Priority

    private let heights: [CGFloat] = [5, 8, 11]

    var body: some View {
        HStack(alignment: .bottom, spacing: 1.5) {
            // indices: 0, 1, 2 — 막대 번호(1부터)가 중요도 이하면 켠다
            ForEach(heights.indices, id: \.self) { index in
                RoundedRectangle(cornerRadius: 1)
                    .fill(index + 1 <= priority.rawValue ? Theme.ink : Theme.off)
                    .frame(width: 3, height: heights[index])
            }
        }
        .frame(width: 14, height: 14, alignment: .bottom)
        .opacity(priority == .none ? 0 : 1)
        .accessibilityLabel("중요도 \(priority.label)")
    }
}

#Preview {
    HStack(spacing: Metrics.s16) {
        ForEach(Priority.allCases, id: \.self) { PriorityBars(priority: $0) }
    }
    .padding()
    .background(Theme.bg)
}
