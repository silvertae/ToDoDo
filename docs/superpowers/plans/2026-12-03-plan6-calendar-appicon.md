# 계획 6 — 직접 그린 날짜 달력 · 앱 아이콘

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 날짜 팝오버의 macOS 기본 달력(`DatePicker .graphical`)을 앱 토큰으로 직접 그린 월 달력으로 바꾸고(키보드로도 고를 수 있게), Leo가 줄 그림으로 앱 아이콘을 넣는다.

**Architecture:** 계획 1~5 구조를 따른다. "이 달의 칸 배치"와 "방향키로 커서를 어디로 옮길지"는 `Logic/MonthGrid`의 순수 함수로 두고 테스트한다. 화면은 `Features/Detail/MonthCalendarView`가 그리고, 기존 `DateChoiceContent`(`DateFieldButton.swift`) 안의 `DatePicker`만 이 뷰로 바꾼다. 상세 패널(언제 할지·마감)과 Quick Entry가 모두 `DateFieldButton`을 쓰므로 한 곳만 바꾸면 둘 다 바뀐다. 앱 아이콘은 macOS 26의 Icon Composer 형식(`ToDoDo/AppIcon.icon`)으로 넣는다. 빌드 설정 `ASSETCATALOG_COMPILER_APPICON_NAME`이 이미 `AppIcon`이라 프로젝트 파일은 건드리지 않는다.

**Tech Stack:** Swift 5 모드(기본 액터 MainActor), SwiftUI(`.onKeyPress`, `@FocusState`, `.onHover`), Swift Testing, macOS 26.0+, Icon Composer(Xcode 27 동봉). 새 외부 의존성 없음.

**Spec:** `docs/superpowers/specs/2026-12-02-todo-app-design.md` ("화면 디자인", "모션과 조작감", "입력과 조작"의 키보드 원칙, "배포") · 토큰: `docs/design-tokens.md` · 이전 계획: `docs/superpowers/plans/2026-12-03-plan5-reminders-perf-dmg.md`

## 범위

- **포함**:
  - 날짜 팝오버의 달력을 직접 그린 월 달력으로 교체. 위의 빠른 선택(오늘·내일)과 "지우기"는 그대로 둔다.
  - 달력 키보드 조작: 방향키로 커서 이동, Return으로 고르기, Esc로 닫기.
  - 앱 아이콘 (Leo가 그림을 준 뒤 실행).
- **바꾸지 않음**: 설정 창의 "마감 알림 시각"(시:분 `DatePicker`). 달력이 아니라서 이번 범위가 아니다.
- **v1에서 하지 않음 (설계 그대로)**: 시간 단위 마감, 기간(범위) 선택, Developer ID 서명·공증.

## Leo 결정 (2026-12-03)

1. 기본 달력 대신 **직접 그린 달력**.
2. 한 주는 **일요일**부터 시작한다(시스템 설정과 상관없이 고정).
3. 달력 안 **키보드 조작을 넣는다**.
4. 앱 아이콘 그림은 **Leo가 나중에 준다**. 작업 3은 그림을 받기 전에는 시작하지 않는다.

## 실행 순서

- 브랜치: main에서 `feat/plan6-calendar-appicon`.
- 순서: **작업 1 → 작업 2**(2가 1의 이름을 쓴다). **작업 3**은 그림을 받으면 1·2와 상관없이 병렬로 실행할 수 있다(파일이 겹치지 않음). **작업 4**로 마무리.
- 그림이 늦어지면 작업 1·2·4(달력 부분)만 먼저 병합하고, 작업 3은 그림을 받은 뒤 같은 계획의 별도 브랜치(`feat/plan6-appicon`)로 진행한다.

## Global Constraints

- 최소 macOS 26.0. `.xcodeproj`는 직접 수정하지 않는다. 폴더 동기화라 파일만 만들거나 지우면 된다.
- SwiftData 모델은 바꾸지 않는다.
- 색·글자·간격은 `docs/design-tokens.md` 값만 쓴다(`Theme`, `Typography`, `Metrics`). 강조색은 라벤더 `#5E6AD2`(`Theme.accent`) 하나뿐이다.
- 모션: 달 바꾸기 등 움직임은 `Motion.standard(reduceMotion:)`(`.snappy(duration: 0.2)`, 동작 줄이기면 즉시)만 쓴다. 애니메이션 중에도 클릭·키 입력을 막지 않는다.
- 날짜는 그날 0시로 저장한다. 고른 값은 지금처럼 `onPick` → `DayNormalizer.startOfDay`를 거친다.
- 달력 계산은 앱이 넘겨준 `calendar`의 복사본에 `firstWeekday = 1`(일요일)만 바꿔 쓴다. 시간대는 넘겨받은 것을 그대로 쓴다.
- 코드 규칙: `Logic/`은 SwiftUI·AppKit을 import하지 않는다. 설계 문서에 없는 기능은 추가하지 않는다. 낯선 Swift/SwiftUI 패턴에는 짧은 한국어 주석. 커밋 메시지는 한국어.
- 테스트: 스위트는 `@MainActor`. 날짜는 `ToDoDoTests/TestDates.swift`의 `testCalendar`와 `day(_:_:_:hour:)`.
- 테스트 명령: `xcodebuild -scheme ToDoDo -destination 'platform=macOS' -derivedDataPath build/DerivedData test -only-testing:ToDoDoTests 2>&1 | grep -E "Test run with|TEST SUCCEEDED|TEST FAILED|error:" | tail -5`
- 화면을 바꾸면 Xcode MCP로 빌드하고 SwiftUI 프리뷰를 다크·라이트로 렌더링해 확인한다.

## Review Focus

1. **달 경계에서 방향키**: 12월 1일에서 ←를 누르면 11월 30일로 가고 보이는 달도 11월로 바뀐다. ↑로 지난주가 이전 달이어도 같다. 작업 1 테스트와 작업 2의 "커서가 보이는 달을 끌고 간다" 규칙.
2. **줄 수가 다른 달**: 4줄(2026년 2월)·6줄(2026년 8월) 달에서도 팝오버 높이가 바뀌지 않는다(항상 6줄 칸). 작업 1 테스트.
3. **⌘D로 연 팝오버**: 마우스 없이 열고 바로 방향키·Return이 먹는다(달력이 포커스를 받음). 작업 2와 작업 4의 손 확인.
4. **날짜가 없는 할 일**: 커서와 보이는 달은 오늘에서 시작하고, 고른 날 표시는 없다. 작업 2 프리뷰.
5. **라이트 모드**: 고른 날(라벤더 채움 + 흰 글자), 오늘 표시, 커서 테두리가 라이트 바탕에서도 구분된다. 작업 2 프리뷰.

---

### 작업 1: 월 달력 규칙 (`Logic/MonthGrid`)

**Files:**
- Create: `ToDoDo/Logic/MonthGrid.swift`
- Test: `ToDoDoTests/MonthGridTests.swift`

**Interfaces:**
- Produces:
  - `enum MonthGrid`
    - `static func sundayFirst(_ calendar: Calendar) -> Calendar` — 복사본에 `firstWeekday = 1`.
    - `static func startOfMonth(_ date: Date, calendar: Calendar) -> Date` — 그달 1일 0시.
    - `static func addMonths(_ n: Int, to month: Date, calendar: Calendar) -> Date` — 결과도 그달 1일 0시.
    - `static func cells(month: Date, calendar: Calendar) -> [Date?]` — 항상 42칸(6주 × 7일). 그달이 아닌 칸은 `nil`. 날짜 칸은 그날 0시.
    - `static let weekdayLabels: [String]` = `["일", "월", "화", "수", "목", "금", "토"]`
    - `static func title(month: Date, calendar: Calendar) -> String` — `"2026년 12월"`.
  - `enum CalendarMove { case left, right, up, down }` 와 `static func move(_ cursor: Date, _ move: CalendarMove, calendar: Calendar) -> Date` (MonthGrid 안) — ←/→ ±1일, ↑/↓ ±7일, 결과는 그날 0시.

- [ ] **Step 1: 실패하는 테스트 작성** (`@Suite @MainActor struct MonthGridTests`, 계산은 `MonthGrid.sundayFirst(testCalendar)`로)
  - `cells_alwaysFortyTwo`: 2026-02, 2026-08, 2026-12 모두 `cells.count == 42`.
  - `cells_december2026_startsTuesday`: 인덱스 0·1은 `nil`, 인덱스 2는 12월 1일 0시, 인덱스 32는 12월 31일 0시, 인덱스 33~41은 `nil`. 날짜 칸 수 31.
  - `cells_february2026_fourRows`: 인덱스 0이 2월 1일(일요일), 인덱스 27이 2월 28일, 28~41은 `nil`.
  - `cells_august2026_sixRows`: 인덱스 6이 8월 1일(토요일), 인덱스 36이 8월 31일.
  - `sundayFirst_ignoresSystemSetting`: `firstWeekday = 2`로 바꾼 캘린더를 넣어도 12월 1일이 인덱스 2.
  - `move_crossesMonth`: 12월 1일 `.left` → 11월 30일, 12월 31일 `.right` → 2027년 1월 1일, 12월 3일 `.up` → 11월 26일, 12월 28일 `.down` → 2027년 1월 4일. 모두 0시.
  - `addMonths_wrapsYear`: 2026년 12월 + 1 → 2027년 1월 1일, 2026년 1월 − 1 → 2025년 12월 1일. 1월 31일이 든 달에 +1 해도 2월 1일(그달 1일 기준).
  - `title_korean`: `"2026년 12월"`. 앞자리 0 없이 `"2027년 1월"`.
- [ ] **Step 2: 실행해서 실패 확인** (테스트 명령, `MonthGrid` 없음으로 컴파일 실패)
- [ ] **Step 3: `MonthGrid` 구현** — 앞 빈칸 수는 `(그달 1일의 weekday − firstWeekday + 7) % 7`. 제목은 `DateComponents`의 year·month로 직접 조립한다(로케일 포맷 차이 방지).
- [ ] **Step 4: 실행해서 통과 확인** (전체 테스트 수가 130 + 새 테스트 수)
- [ ] **Step 5: 커밋** — `feat: 월 달력 칸 배치와 방향키 이동 규칙`

### 작업 2: 직접 그린 달력 화면 (`MonthCalendarView`)

**Files:**
- Create: `ToDoDo/Features/Detail/MonthCalendarView.swift`
- Modify: `ToDoDo/Features/Detail/DateFieldButton.swift` (`DateChoiceContent` 안의 `DatePicker` 블록과 그 주석만 교체, 팝오버 크기 260 유지)

**Interfaces:**
- Consumes: 작업 1의 `MonthGrid`, `CalendarMove`. 기존 `DateChoiceContent(currentDate:today:calendar:onPick:onClear:onCancel:)`는 그대로.
- Produces: `struct MonthCalendarView: View` — `init(selected: Date?, today: Date, calendar: Calendar, onPick: (Date) -> Void)`.

화면 규칙 (값은 모두 토큰):

| 부분 | 모양 |
|---|---|
| 머리줄 | 왼쪽 `‹`, 가운데 `MonthGrid.title`(`Typography.sidebarItemSelected`, `Theme.ink`), 오른쪽 `›`. 화살표는 `Theme.subtle`, 누르면 보이는 달 ±1 |
| 요일 줄 | `MonthGrid.weekdayLabels`, `Typography.caption`, `Theme.subtle` |
| 날짜 칸 | 7열 `LazyVGrid`, 칸 32×32, 모서리 `Metrics.radiusControl`, 숫자 `Typography.sidebarItem` + `.monospacedDigit()`, 글자 `Theme.ink`. `nil` 칸은 빈 자리 |
| 고른 날 | 바탕 `Theme.accent`, 글자 `Theme.onAccent` |
| 오늘 (고른 날이 아닐 때) | 글자 `Theme.accent`, 굵기 medium |
| 지난 날 | 글자 `Theme.subtle` (고를 수는 있음) |
| 마우스 올림 | 바탕 `Theme.sel` |
| 키보드 커서 | 칸 안쪽 2px `Theme.focusRing` 테두리 (목록의 선택된 줄과 같은 표시) |

동작 규칙:
- 처음 열릴 때 커서와 보이는 달 = `selected ?? today`.
- 칸을 누르거나 Return → `onPick(커서 날짜)`. 팝오버를 닫는 일은 지금처럼 `DateChoiceContent`가 한다.
- 방향키 → `MonthGrid.move`. 커서가 보이는 달을 벗어나면 보이는 달을 커서의 달로 바꾼다.
- `‹ ›`로 달을 넘기면 커서도 새 달의 같은 날로 옮긴다(그달에 없는 날이면 마지막 날, 예: 1/31 → 2/28, 윤년 2028이면 2/29). 커서가 늘 보이는 달에 있어 Return은 보이는 날만 고른다(`MonthGrid.cursorMovingMonths`).
  - 계획 7에서 변경(리뷰 6번): 예전 결정은 "달만 넘기고 커서는 그대로"였는데, 그러면 Return이 화면에 보이지 않는 날짜를 확정했다.
- Esc는 기존 `DateChoiceContent`의 `.onExitCommand`가 처리한다.
- 팝오버가 열리면 달력이 키보드 포커스를 받는다(`.focusable()` + `@FocusState`, `.onAppear`에서 포커스). 포커스 테두리(시스템 파란 링)는 숨긴다(`.focusEffectDisabled()`).
- 달이 바뀔 때 칸 묶음을 `Motion.standard(reduceMotion:)`로 바꾼다(가로 이동 대신 겹쳐 사라짐). 동작 줄이기면 즉시.

- [ ] **Step 1: `MonthCalendarView` 작성** — 위 표와 규칙대로. 칸 하나는 작은 private 뷰로 나눈다.
- [ ] **Step 2: `DateChoiceContent`의 `DatePicker`를 `MonthCalendarView(selected: currentDate, today: today, calendar: calendar, onPick: onPick)`로 교체** — `.tint`·`AccentColor` 관련 주석은 지운다.
- [ ] **Step 3: 프리뷰 추가·확인** — `MonthCalendarView.swift`에 프리뷰 3개: "고른 날 있음 · 다크", "날짜 없음 · 라이트", "6줄 달(2026-08) · 다크". 기존 "날짜 팝오버" 프리뷰도 렌더링한다. Xcode MCP `RenderPreview`로 4개 모두 렌더링해 표의 모양과 맞는지 본다.
- [ ] **Step 4: 빌드와 전체 테스트 통과**
- [ ] **Step 5: 커밋** — `feat: 날짜 팝오버를 직접 그린 월 달력으로 교체`

### 작업 3: 앱 아이콘 (Leo의 그림을 받은 뒤)

**전제:** Leo가 그림을 준다. 가장 좋은 형태는 **투명 바탕의 SVG**(전경 모양만)이고, 1024×1024 PNG도 된다. 바탕색은 Icon Composer에서 정한다.

**Files:**
- Create: `ToDoDo/AppIcon.icon` (Icon Composer 문서, 폴더 형태)
- Delete: `ToDoDo/Assets.xcassets/AppIcon.appiconset` (지금 비어 있음. 같은 이름이 둘이면 헷갈리므로 지운다)
- Create: `docs/app-icon/` 아래에 Leo가 준 원본 그림 보관

- [ ] **Step 1: 원본 보관** — 받은 파일을 `docs/app-icon/`에 둔다.
- [ ] **Step 2: Icon Composer로 `AppIcon.icon` 만들기** — Xcode 메뉴 Xcode → Open Developer Tool → Icon Composer. 그림을 레이어로 끌어 넣고, 바탕을 정하고, Default·Dark·Tinted 모양을 확인한 뒤 `ToDoDo/AppIcon.icon`으로 저장한다. 앱을 다루기 어려우면 이 단계는 Leo가 하고, 저장 위치만 맞춘다.
- [ ] **Step 3: 빈 `AppIcon.appiconset` 삭제**
- [ ] **Step 4: 빌드 확인** — 빌드가 통과하고, 빌드된 `ToDoDo.app/Contents/Resources/`에 `AppIcon.icns` 또는 `Assets.car` 안의 앱 아이콘이 들어 있다. 실행해서 Dock·Finder·"ToDoDo에 관하여"에 아이콘이 보인다.
- [ ] **Step 5: .dmg 확인** — `scripts/make-dmg.sh`로 만든 .dmg를 열었을 때 앱 아이콘이 보인다.
- [ ] **Step 6: 커밋** — `feat: 앱 아이콘 추가`

### 작업 4: 마무리

- [ ] **Step 1: 전체 테스트와 빌드 통과**
- [ ] **Step 2: 손 확인 (Leo)**
  - 상세 패널에서 "마감"을 눌러 달력이 열리고, 날을 누르면 저장·닫힘.
  - 할 일을 고르고 ⌘D → 마우스 없이 방향키로 다음 달까지 이동 → Return으로 저장.
  - ‹ › 로 달 넘기기, Esc로 닫기, "지우기".
  - Quick Entry에서도 같은 달력이 열린다.
  - 라이트·다크 모드, 동작 줄이기 켰을 때.
- [ ] **Step 3: 병합** — main에 병합하고 GitHub에 푸시한다.

**검증 기록 (2026-12-03, `93eb374`)** — `MonthGridTests` 통과. Xcode MCP 다크·라이트 프리뷰에서 달력의 선택·오늘·커서 표시를 확인했다. Debug 번들에서 `AppIcon.icns`, `Assets.car`의 앱 아이콘, `Info.plist`의 `AppIcon` 지정을 확인했다. Release DMG에도 앱 아이콘 리소스가 들어 있다. 실제 조작과 Dock·Finder·정보 창의 아이콘 표시는 수동 검증 항목에 포함된다.
