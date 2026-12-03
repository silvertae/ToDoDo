import CoreGraphics
import Testing
@testable import ToDoDo

struct PaneLayoutTests {
    @Test func 기본_너비와_남은_공간을_쓴다() {
        let layout = PaneLayout()
        let widths = layout.widths(in: 1_296)
        #expect(widths == [.sidebar: 236, .list: 684, .detail: 360])
    }

    @Test func 경계선에_맞는_패널만_조절한다() {
        var layout = PaneLayout()
        layout.resize(.sidebar, width: 276, in: 1_296)
        layout.resize(.detail, width: 320, in: 1_296)
        #expect(layout.widths(in: 1_296) == [.sidebar: 276, .list: 684, .detail: 320])
    }

    @Test func 드래그로_이웃_패널을_최소_너비보다_줄이지_않는다() {
        var layout = PaneLayout()
        layout.resize(.sidebar, width: 1_000, in: 1_016)
        #expect(layout.widths(in: 1_016) == [.sidebar: 220, .list: 420, .detail: 360])
    }

    @Test func 접은_패널_공간을_나눠_쓰고_펼치면_이전_너비를_복원한다() {
        var layout = PaneLayout()
        layout.resize(.detail, width: 430, in: 1_296)
        layout.toggle(.detail)
        #expect(layout.widths(in: 1_296) == [.sidebar: 236, .list: 1_052])
        layout.toggle(.detail)
        #expect(layout.widths(in: 1_296)[.detail] == 430)
    }

    @Test func 가운데를_접으면_두_패널의_경계선으로_조절한다() {
        var layout = PaneLayout()
        layout.toggle(.list)
        layout.resize(.sidebar, width: 320, in: 1_000)
        #expect(layout.widths(in: 1_000) == [.sidebar: 320, .detail: 672])
    }

    @Test func 마지막_패널은_접히지_않는다() {
        var layout = PaneLayout()
        layout.toggle(.sidebar)
        layout.toggle(.list)
        layout.toggle(.detail)
        #expect(layout.visible == [.detail])
        #expect(layout.widths(in: 820) == [.detail: 820])
    }
}
