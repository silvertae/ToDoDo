import SwiftUI

/// 토큰 확인용 견본 (프리뷰 전용).
struct TokenPreview: View {
    private let tokens: [(String, Color)] = [
        ("bg", Theme.bg), ("side", Theme.side), ("panel", Theme.panel), ("card", Theme.card),
        ("raise", Theme.raise), ("sel", Theme.sel), ("pop", Theme.pop), ("line", Theme.line),
        ("line2", Theme.line2), ("ink", Theme.ink), ("muted", Theme.muted), ("subtle", Theme.subtle),
        ("off", Theme.off), ("accent", Theme.accent), ("accentHover", Theme.accentHover),
        ("focusRing", Theme.focusRing),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: Metrics.s16) {
            Text("오늘").font(Typography.listTitle).tracking(Typography.listTitleTracking)
            Text("상세 제목").font(Typography.detailTitle).tracking(Typography.detailTitleTracking)
            Text("할 일 제목 14").font(Typography.taskTitle)
            Text("사이드바 항목 13").font(Typography.sidebarItem)
            Text("보조 정보 12").font(Typography.caption).foregroundStyle(Theme.subtle)
            Text("⌘⇧L 12:30").font(Typography.mono).foregroundStyle(Theme.muted)

            LazyVGrid(columns: Array(repeating: GridItem(.fixed(100), spacing: Metrics.s8), count: 4),
                      alignment: .leading, spacing: Metrics.s8) {
                ForEach(tokens, id: \.0) { name, color in
                    VStack(spacing: Metrics.s4) {
                        RoundedRectangle(cornerRadius: Metrics.radiusControl)
                            .fill(color)
                            .frame(height: 36)
                            .overlay(RoundedRectangle(cornerRadius: Metrics.radiusControl)
                                .stroke(Theme.line2, lineWidth: 1))
                        Text(name).font(Typography.caption).foregroundStyle(Theme.subtle)
                    }
                }
            }

            HStack(spacing: Metrics.s12) {
                ForEach(GroupColor.allCases, id: \.self) { group in
                    VStack(spacing: Metrics.s4) {
                        Circle().fill(group.color).frame(width: 20, height: 20)
                        Text(group.label).font(Typography.caption).foregroundStyle(Theme.subtle)
                    }
                }
            }
        }
        .foregroundStyle(Theme.ink)
        .padding(Metrics.s24)
        .frame(width: 460, alignment: .leading)
        .background(Theme.bg)
    }
}

#Preview("다크") { TokenPreview().preferredColorScheme(.dark) }
#Preview("라이트") { TokenPreview().preferredColorScheme(.light) }
