import CoreGraphics
import Testing
@testable import ToDoDo

struct PaneLayoutTests {
    @Test func 사이드바를_뺀_공간을_목록이_채운다() {
        let layout = PaneLayout()
        #expect(layout.widths(in: 1_296) == [.sidebar: 236, .list: 1_052])
    }

    @Test func 경계선을_끌면_사이드바와_목록의_너비가_함께_바뀐다() {
        var layout = PaneLayout()
        layout.resize(.sidebar, width: 276, in: 1_296)
        #expect(layout.widths(in: 1_296) == [.sidebar: 276, .list: 1_012])
    }

    @Test func 사이드바를_넓혀도_목록은_최소_너비를_유지한다() {
        var layout = PaneLayout()
        layout.resize(.sidebar, width: 1_000, in: 640)
        #expect(layout.widths(in: 640) == [.sidebar: 212, .list: 420])
    }

    @Test func 좁은_창에서도_각_영역의_최소_너비를_유지한다() {
        let layout = PaneLayout()
        #expect(layout.minimumWidth == 608)
        #expect(layout.widths(in: 500) == [.sidebar: 180, .list: 420])
    }

    @Test func 사이드바를_접으면_목록이_창을_채우고_펼치면_이전_너비로_돌아간다() {
        var layout = PaneLayout()
        layout.resize(.sidebar, width: 320, in: 1_000)
        layout.toggle(.sidebar)
        #expect(layout.widths(in: 1_000) == [.list: 1_000])
        #expect(layout.minimumWidth == 420)
        layout.toggle(.sidebar)
        #expect(layout.widths(in: 1_000) == [.sidebar: 320, .list: 672])
    }
}
