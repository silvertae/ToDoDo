# 계획 1 — 기반: 모델 · 목록 규칙 · 디자인 토큰 · 3단 뼈대

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** SwiftData 모델과 목록 규칙(오늘·다가오는 일·고정됨·Logbook, 정렬)을 테스트와 함께 만들고, E 시안의 3단 화면에 실제 데이터를 띄워 할 일 추가·완료·제목/메모 편집까지 되게 한다.

**Architecture:** 화면은 `@Query`로 미완료·완료 할 일을 통째로 읽고, 어떤 목록에 들어가는지와 순서는 `Logic/`의 순수 함수(`ListRules`, `TodoSort`, `DueText`)가 정한다. 날짜 조건을 `#Predicate`에 넣지 않는 이유: 규칙을 테스트하기 쉽고, 할 일 1,000개 수준에서는 메모리 필터링으로 충분하다. 화면 상태(선택된 목록·할 일, 오늘 날짜)는 `@Observable` 객체 `AppState` 하나에 둔다.

**Tech Stack:** Swift 5 모드(프로젝트 기본값, 기본 액터 MainActor), SwiftUI, SwiftData, Swift Testing, macOS 26.0+. 외부 의존성 없음 (KeyboardShortcuts는 계획 4에서 추가).

**Spec:** `docs/superpowers/specs/2026-12-02-todo-app-design.md` · 토큰: `docs/design-tokens.md` · 시안: `docs/mockups/E-dark.png`, `E-light.png`, `E-Combined.html`

## 전체 로드맵 (이 문서는 계획 1)

설계 범위가 커서 계획을 다섯 개로 나눈다. 각 계획이 끝나면 앱이 빌드되고 그때까지의 기능을 실제로 쓸 수 있다.

1. **기반** (이 문서): 모델, 목록 규칙, 디자인 토큰, 3단 뼈대, 추가·완료·제목/메모 편집
2. **편집**: 상세 패널 전체 편집(When·마감·중요도·태그·고정·하위 할 일 드래그), 그룹 추가·편집·색·순서 드래그·삭제, 태그 목록
3. **조작감**: 키보드 조작 전체(↑↓, Space, ⌘T/⌘D/⌘P/⌘⇧M), 완료·삭제 되돌리기, 모션 적용표, 동작 줄이기, 햅틱
4. **찾기와 입력**: ⌘K 검색(제목·메모·하위 할 일·태그, Logbook 포함), Quick Entry(NSPanel + KeyboardShortcuts), 설정 화면
5. **마무리**: 마감 알림(UserNotifications), 할 일 1,000개 성능 확인, .dmg 빌드 스크립트

## Global Constraints

- 최소 macOS 26.0 (앱·테스트 대상 모두).
- `.xcodeproj`(project.xcproj)는 직접 수정하지 않는다. 설정 변경은 Xcode 화면에서 사람이 하거나 Xcode MCP로 한다. 파일은 폴더 동기화 방식이라 만들기만 하면 프로젝트에 포함된다.
- SwiftData 모델은 CloudKit 제약을 따른다: 모든 속성은 선택적이거나 기본값 보유, `@Attribute(.unique)` 금지, 관계는 선택적이고 역관계를 명시.
- 색·글자·간격은 `docs/design-tokens.md` 값만 쓴다. 앱 강조색은 라벤더 `#5E6AD2` 하나. 마감 임박은 빨간색이 아니라 굵은 글씨로 표시한다.
- 모션은 `.snappy`/`.smooth`, 0.2초 안팎, 입력을 막지 않는다.
- `Models/`와 `Logic/`은 AppKit을 import하지 않는다 (나중에 iPhone과 공유).
- 코드는 단순하게, 낯선 Swift/SwiftUI 패턴에는 짧은 한국어 주석.
- 설계 문서에 없는 기능은 추가하지 않는다.
- 커밋 메시지는 한국어. 각 작업 끝에 커밋한다.
- 타입 이름은 Swift 표준 타입과 겹치지 않게 `TodoItem`, `TodoGroup`, `TodoTag`, `Subtask`로 한다 (`Task`·`TaskGroup`은 Swift 동시성, `Tag`는 Swift Testing과 충돌).

## Review Focus

1. **앱을 켜 둔 채 자정이 지남**: 오늘 목록이 새 날짜 기준으로 바뀌어야 한다. → 작업 3의 규칙 테스트(다른 `today` 주입) + 작업 6의 `AppState.today` 갱신(수동 확인 단계 포함).
2. **When이 오늘이고 마감이 다음 주인 할 일**: 오늘에만 나오고 다가오는 일에는 나오지 않아야 한다 (같은 할 일이 두 목록에 중복되지 않음 — 설계가 정하지 않아 이 계획이 정한 값). → 작업 3 테스트.
3. **When·마감이 이미 지난 미완료 할 일**: 오늘 목록에 남아 있어야 하고, 지난 마감은 굵게 표시된다. → 작업 3·4 테스트.
4. **완료한 고정 할 일**: 고정됨·오늘·그룹 목록에서 빠지고 Logbook에만 나와야 한다. → 작업 3 테스트.
5. **제목이 빈 할 일** (⌘N 후 아무것도 안 쓰고 다른 곳 클릭): 목록에 "제목 없음"으로 보이고 사라지지 않는다. → 작업 2 테스트.

---

### Task 1: 프로젝트 준비 (Xcode 화면 작업 + 기준 빌드)

이 작업의 1~3단계는 **사용자(Leo)가 Xcode 화면에서** 한다. 구현자는 안내만 하고 4단계부터 진행한다.

**Files:**
- (Xcode 설정만 변경, 코드 파일 없음)

- [ ] **Step 1: Xcode MCP 연결 (사용자, 터미널)**

```bash
claude mcp add --transport stdio xcode -- xcrun mcpbridge
```
Claude Code를 다시 시작한 뒤 Xcode MCP 도구가 보이면 성공.

- [ ] **Step 2: 최소 macOS를 26.0으로 (사용자, Xcode)**

프로젝트 → ToDoDo, ToDoDoTests 대상 각각 → General → Minimum Deployments → macOS **26.0**. 프로젝트 수준 Build Settings의 `macOS Deployment Target`도 26.0.

- [ ] **Step 3: UI 테스트 대상 삭제 (사용자, Xcode)**

ToDoDoUITests 대상을 삭제하고(대상 목록에서 − ), `ToDoDoUITests/` 폴더도 휴지통으로. 스킴 ToDoDo의 Test 항목에서 사라졌는지 확인.

- [ ] **Step 4: 기준 빌드·테스트**

Xcode MCP의 빌드/테스트 도구를 쓰거나, 없으면:
Run: `xcodebuild -scheme ToDoDo -destination 'platform=macOS' test 2>&1 | tail -5`
Expected: `** TEST SUCCEEDED **`. 서명 오류가 나면 사용자에게 Signing & Capabilities → Team을 Personal Team(또는 "Sign to Run Locally")으로 지정해 달라고 요청.

- [ ] **Step 5: 커밋**

```bash
git add -A
git commit -m "chore: 최소 macOS 26.0으로 변경, UI 테스트 대상 제거"
```

---

### Task 2: SwiftData 모델과 컨테이너

템플릿의 `Item`·`ContentView`를 지우고 설계의 데이터 구조로 바꾼다.

**Files:**
- Delete: `ToDoDo/Item.swift`, `ToDoDo/ContentView.swift`
- Create: `ToDoDo/Models/Priority.swift`, `ToDoDo/Models/GroupColor.swift`, `ToDoDo/Models/TodoGroup.swift`, `ToDoDo/Models/TodoItem.swift`, `ToDoDo/Models/Subtask.swift`, `ToDoDo/Models/TodoTag.swift`, `ToDoDo/Models/AppSchema.swift`
- Create: `ToDoDo/Features/Shell/RootView.swift` (임시: `Text("ToDoDo")`, 작업 6에서 채움)
- Modify: `ToDoDo/ToDoDoApp.swift`
- Test: `ToDoDoTests/ModelTests.swift` (템플릿 `ToDoDoTests.swift`는 삭제)

**Interfaces:**
- Produces:
  - `enum Priority: Int, CaseIterable { case none = 0, low, medium, high }` + `var label: String` ("없음","낮음","보통","높음")
  - `enum GroupColor: String, CaseIterable { case lavender, blue, teal, green, yellow, orange, red, purple }` (색 값은 작업 5의 Design에서)
  - `@Model final class TodoGroup { var name: String = ""; var colorRaw: String = GroupColor.lavender.rawValue; var order: Int = 0; var items: [TodoItem]? = [] }` + `var color: GroupColor { get set }`
  - `@Model final class TodoItem { var title: String = ""; var notes: String = ""; var whenDate: Date?; var deadline: Date?; var priorityRaw: Int = 0; var isPinned: Bool = false; var group: TodoGroup?; var tags: [TodoTag]? = []; var subtasks: [Subtask]? = []; var completedAt: Date?; var createdAt: Date = Date() }`
    - `var priority: Priority { get set }`, `var isCompleted: Bool`, `var displayTitle: String` (공백뿐이면 "제목 없음"), `var sortedSubtasks: [Subtask]` (order 순), `var subtaskProgress: (done: Int, total: Int)`, `var sortedTags: [TodoTag]` (이름순)
  - `@Model final class Subtask { var title: String = ""; var isDone: Bool = false; var order: Int = 0; var item: TodoItem? }`
  - `@Model final class TodoTag { var name: String = ""; var items: [TodoItem]? = [] }`
  - 관계: `TodoGroup.items` ↔ `TodoItem.group` (삭제 규칙 `.nullify` — 그룹을 지우면 할 일은 미분류로), `TodoItem.subtasks` ↔ `Subtask.item` (`.cascade`), `TodoItem.tags` ↔ `TodoTag.items` (`.nullify`). 역관계는 한쪽에 `@Relationship(deleteRule:inverse:)`로 명시.
  - `enum AppSchema { static let models: [any PersistentModel.Type]; static func makeContainer(inMemory: Bool) throws -> ModelContainer }`

- [ ] **Step 1: 실패하는 테스트 작성** — `ToDoDoTests/ModelTests.swift`, `@MainActor struct ModelTests`, 각 테스트는 `AppSchema.makeContainer(inMemory: true)`의 `mainContext` 사용

```swift
@Test func 빈_제목은_제목_없음으로_보인다() {
    let item = TodoItem(); item.title = "   "
    #expect(item.displayTitle == "제목 없음")
}
@Test func 하위_할일_진행률과_순서() throws {
    // order 2,0,1 로 3개 추가, order 0만 완료
    #expect(item.sortedSubtasks.map(\.order) == [0, 1, 2])
    #expect(item.subtaskProgress.done == 1)
    #expect(item.subtaskProgress.total == 3)
}
@Test func 할일을_지우면_하위_할일도_지워진다() throws {
    // 할 일 1 + 하위 2 저장 → 할 일 삭제 → save → fetch(Subtask) 개수 0
}
@Test func 그룹을_지우면_할일은_미분류가_된다() throws {
    // 그룹 1 + 할 일 1 저장 → 그룹 삭제 → save → 할 일 남아 있고 item.group == nil
}
@Test func 중요도_기본값은_없음() { #expect(TodoItem().priority == .none) }
```

- [ ] **Step 2: 테스트가 실패하는지 확인**

Run: `xcodebuild -scheme ToDoDo -destination 'platform=macOS' test -only-testing:ToDoDoTests/ModelTests 2>&1 | tail -5`
Expected: 컴파일 실패 (`TodoItem` 없음)

- [ ] **Step 3: 모델 파일 작성, `Item.swift`·`ContentView.swift` 삭제, `ToDoDoApp`이 `AppSchema.makeContainer(inMemory: false)`와 `RootView()`를 쓰도록 수정**

각 모델에 `init()`(인자 없음)을 두고, 필요한 값은 생성 후 대입한다. `@Model`, `@Relationship`, 계산 속성에 한국어 주석.

- [ ] **Step 4: 테스트 통과 확인** — 같은 명령, Expected: `** TEST SUCCEEDED **`

- [ ] **Step 5: 커밋** — `git commit -m "feat: SwiftData 모델(그룹·할 일·하위 할 일·태그) 추가"`

---

### Task 3: 목록 규칙과 정렬

**Files:**
- Create: `ToDoDo/Logic/SmartList.swift`, `ToDoDo/Logic/ListRules.swift`, `ToDoDo/Logic/TodoSort.swift`
- Test: `ToDoDoTests/ListRulesTests.swift`, `ToDoDoTests/TestDates.swift` (공용 날짜 헬퍼)

**Interfaces:**
- Consumes: `TodoItem`, `TodoGroup`, `TodoTag` (작업 2)
- Produces:
  - `enum SmartList: String, CaseIterable, Identifiable { case today, upcoming, pinned, logbook }` + `title` ("오늘","다가오는 일","고정됨","Logbook") + `symbol` (SF Symbol: `star`, `calendar`, `pin`, `checkmark.square`)
  - `struct ListRules { let today: Date; let calendar: Calendar }`
    - `func isInToday(_ item: TodoItem) -> Bool` — 미완료 && (When의 날 ≤ 오늘 || 마감의 날 ≤ 오늘)
    - `func isUpcoming(_ item: TodoItem) -> Bool` — 미완료 && !isInToday && (When의 날 > 오늘 || 마감의 날 > 오늘)
    - `func upcomingDay(_ item: TodoItem) -> Date?` — 오늘 이후인 When·마감 중 이른 날의 `startOfDay`
    - `func items(for list: SmartList, from all: [TodoItem]) -> [TodoItem]` — today/upcoming/pinned는 `TodoSort.sorted`, logbook은 `completedAt` 최근순. upcoming은 `upcomingDay` 오름차순 후 같은 날 안에서 `TodoSort` 규칙.
    - `func upcomingSections(from all: [TodoItem]) -> [(day: Date, items: [TodoItem])]`
    - `func items(in group: TodoGroup?, from all: [TodoItem]) -> [TodoItem]` — 미완료만, `nil`이면 미분류
    - `func items(tagged tag: TodoTag, from all: [TodoItem]) -> [TodoItem]` — 미완료만
    - `func count(for list: SmartList, from all: [TodoItem]) -> Int`
  - `enum TodoSort { static func sorted(_ items: [TodoItem]) -> [TodoItem] }` — 고정 먼저 → 마감 이른 순(없으면 뒤) → 중요도 높은 순 → 만든 시각 이른 순
- 날짜 비교는 항상 `calendar.startOfDay`로 날 단위. `Date()`를 직접 부르지 않는다 (today 주입).

- [ ] **Step 1: 공용 헬퍼와 실패하는 테스트 작성**

`TestDates.swift`: 서울 시간대 그레고리력 `testCalendar`, `func day(_ y: Int, _ m: Int, _ d: Int, hour: Int = 9) -> Date`. 기준 오늘 = `day(2026,12,2)`. `@MainActor struct ListRulesTests`.

```swift
@Test func 오늘_When이나_지난_When은_오늘에_들어간다()        // when 12/2, 12/1 → true / when 12/3 → false
@Test func 오늘_마감이나_지난_마감은_오늘에_들어간다()         // deadline 12/2 23:59, 11/30 → true
@Test func When_오늘_마감_다음주는_오늘에만_나온다()           // isInToday true, isUpcoming false
@Test func 내일_이후_When이나_마감은_다가오는_일()             // when 12/3 → upcoming, upcomingDay == day(2026,12,3) startOfDay
@Test func 다가오는_일_날짜는_더_이른_쪽()                     // when 12/9, deadline 12/5 → upcomingDay 12/5
@Test func 날짜_없는_할일은_어느_자동목록에도_없다()          // 고정 아님 → today/upcoming/pinned 모두 false
@Test func 고정만으로는_오늘에_들어가지_않는다()               // isPinned, 날짜 없음 → today 아님, pinned 목록엔 있음
@Test func 완료한_고정_할일은_Logbook에만_있다()               // completedAt 설정 → today/pinned/그룹 목록에 없음, logbook에 있음
@Test func 자정이_지나면_어제의_다가오는_일이_오늘이_된다()    // when 12/3: today=12/2 → upcoming, today=12/3 → today
@Test func 정렬_고정_마감_중요도_만든순()                      // 기대 순서를 제목 배열로 #expect
@Test func Logbook은_최근_완료순()
@Test func 그룹_nil은_미분류만()
@Test func 다가오는_일_구역은_날짜별로_묶인다()               // 12/5 두 개, 12/9 하나 → 구역 2개, 첫 구역 2개
```

- [ ] **Step 2: 실패 확인** — `-only-testing:ToDoDoTests/ListRulesTests`, Expected: 컴파일 실패
- [ ] **Step 3: `SmartList`, `ListRules`, `TodoSort` 구현**
- [ ] **Step 4: 통과 확인** — Expected: `** TEST SUCCEEDED **`
- [ ] **Step 5: 커밋** — `git commit -m "feat: 자동 목록 규칙과 정렬 추가"`

---

### Task 4: 날짜 표시 문구

목록 줄 오른쪽 마감 문구, 상세 패널의 When·마감 문구, 임박 여부(굵게)를 정한다. 시안 기준: 줄 `오늘 마감`, `12/4 금 마감` / 상세 `12월 4일 (금) · D-2`.

**Files:**
- Create: `ToDoDo/Logic/DueText.swift`
- Test: `ToDoDoTests/DueTextTests.swift`

**Interfaces:**
- Produces: `struct DueText { let today: Date; let calendar: Calendar }` (로케일 `ko_KR` 고정)
  - `func rowDeadline(_ deadline: Date) -> String` — 오늘이면 `"오늘 마감"`, 아니면 `"M/d E 마감"`
  - `func detailDeadline(_ deadline: Date) -> String` — `"M월 d일 (E) · D-n"`, 오늘은 `· D-day`, 지남은 `· D+n`
  - `func detailWhen(_ when: Date) -> String` — `"오늘"`, `"내일"`, 그 외 `"M월 d일 (E)"`
  - `func isImminent(_ deadline: Date) -> Bool` — 마감까지 2일 이하(지난 마감 포함). 이 계획이 정한 값: 시안에서 D-2가 굵게 표시됨.

- [ ] **Step 1: 실패하는 테스트**

```swift
// today = 2026-12-02(수)
#expect(text.rowDeadline(day(2026,12,2)) == "오늘 마감")
#expect(text.rowDeadline(day(2026,12,4)) == "12/4 금 마감")
#expect(text.detailDeadline(day(2026,12,4)) == "12월 4일 (금) · D-2")
#expect(text.detailDeadline(day(2026,12,2)) == "12월 2일 (수) · D-day")
#expect(text.detailDeadline(day(2026,11,30)) == "11월 30일 (월) · D+2")
#expect(text.detailWhen(day(2026,12,3)) == "내일")
#expect(text.isImminent(day(2026,12,4)) == true)
#expect(text.isImminent(day(2026,12,5)) == false)
#expect(text.isImminent(day(2026,11,30)) == true)
```

- [ ] **Step 2: 실패 확인** — `-only-testing:ToDoDoTests/DueTextTests`
- [ ] **Step 3: `DueText` 구현** (`DateFormatter` 대신 `Date.FormatStyle`에 `.locale(Locale(identifier: "ko_KR"))`와 calendar 지정; 일수 차이는 `calendar.dateComponents([.day], from: startOfDay, to: startOfDay)`)
- [ ] **Step 4: 통과 확인**
- [ ] **Step 5: 커밋** — `git commit -m "feat: 마감·When 표시 문구 추가"`

---

### Task 5: 디자인 토큰과 외관 모드

**Files:**
- Create: `ToDoDo/Design/Theme.swift`, `ToDoDo/Design/Metrics.swift`, `ToDoDo/Design/Typography.swift`, `ToDoDo/Design/Motion.swift`, `ToDoDo/Design/GroupColor+Color.swift`, `ToDoDo/Design/AppearanceMode.swift`, `ToDoDo/Design/TokenPreview.swift` (프리뷰 전용 견본)
- Test: `ToDoDoTests/AppearanceModeTests.swift`

**Interfaces:**
- Produces:
  - `enum Theme { static let bg, side, panel, card, raise, sel, pop, line, line2, ink, muted, subtle, off, accent, accentHover, focusRing: Color }` — `docs/design-tokens.md` 색상 표의 다크/라이트 값 그대로. 라이트·다크 자동 전환은 `NSColor(name:dynamicProvider:)`로 만든 `Color(light: UInt32, dark: UInt32)` 헬퍼(`focusRing`은 alpha 0.5).
  - `extension GroupColor { var color: Color; var label: String }` — 팔레트 표 값 (라벤더 #5E6AD2 … 보라 #C266D9)
  - `enum Metrics` — 간격 `s4,s8,s12,s16,s24,s32`, 모서리 `radiusControl 8, radiusCard 12, radiusSidebarItem 6`, 너비 `sidebarWidth 236, detailWidth 360`
  - `enum Typography` — `listTitle`(28/semibold, 자간 -0.6), `detailTitle`(20/semibold, -0.3), `taskTitle`(14), `sidebarItem`(13), `caption`(12), `mono`(12, monospaced). 자간은 `.tracking()`으로 뷰에서 적용하므로 `listTitleTracking: CGFloat = -0.6` 등 상수도 함께.
  - `enum Motion { static func standard(reduceMotion: Bool) -> Animation? }` — `.snappy(duration: 0.2)`, 동작 줄이기면 `nil`
  - `enum AppearanceMode: String, CaseIterable { case system, light, dark }` + `var colorScheme: ColorScheme?` + `func toggled(current: ColorScheme) -> AppearanceMode` (현재 보이는 모드의 반대로; ⌘⇧L용)

- [ ] **Step 1: 실패하는 테스트**

```swift
#expect(AppearanceMode.system.colorScheme == nil)
#expect(AppearanceMode.dark.colorScheme == .dark)
#expect(AppearanceMode.system.toggled(current: .dark) == .light)
#expect(AppearanceMode.light.toggled(current: .light) == .dark)
```

- [ ] **Step 2: 실패 확인** — `-only-testing:ToDoDoTests/AppearanceModeTests`
- [ ] **Step 3: Design 파일 구현.** `TokenPreview.swift`에 모든 색 토큰·그룹 색·글자 견본을 보여 주는 뷰와 `#Preview("다크") { … .preferredColorScheme(.dark) }`, `#Preview("라이트")`
- [ ] **Step 4: 테스트 통과 + 프리뷰 확인** — Xcode MCP로 `TokenPreview` 다크·라이트 프리뷰를 렌더링해 `docs/design-tokens.md` 값과 눈으로 대조
- [ ] **Step 5: 커밋** — `git commit -m "feat: 디자인 토큰과 외관 모드 추가"`

---

### Task 6: 3단 화면 뼈대

E 시안(`docs/mockups/E-dark.png`) 배치를 실제 데이터로 그린다. 사이드바 → 목록 → 상세.

**Files:**
- Create: `ToDoDo/Features/Shell/AppState.swift`, `ToDoDo/Features/Sidebar/SidebarView.swift`, `ToDoDo/Features/TaskList/TaskListView.swift`, `ToDoDo/Features/TaskList/TaskRowView.swift`, `ToDoDo/Features/TaskList/PriorityBars.swift`, `ToDoDo/Features/TaskList/ShortcutHintBar.swift`, `ToDoDo/Features/Detail/DetailView.swift`, `ToDoDo/Features/Preview/PreviewData.swift`
- Modify: `ToDoDo/Features/Shell/RootView.swift`, `ToDoDo/ToDoDoApp.swift`
- Test: `ToDoDoTests/AppStateTests.swift`

**Interfaces:**
- Consumes: 작업 2~5 전부
- Produces:
  - `enum SidebarSelection: Hashable { case smart(SmartList), group(PersistentIdentifier), unclassified, tag(PersistentIdentifier) }`
  - `@Observable final class AppState { var sidebar: SidebarSelection = .smart(.today); var selectedItemID: PersistentIdentifier?; var today: Date; init(today: Date = Date()); func refreshToday(now: Date = Date()); var rules: ListRules; var dueText: DueText }` — `refreshToday`는 날이 바뀌었을 때만 `today`를 바꾼다.
  - `func makeNewItem(in context: ModelContext, groups: [TodoGroup], tags: [TodoTag]) -> TodoItem` (AppState 메서드) — 현재 사이드바 선택에 맞춘 기본값: 오늘 → When=오늘, 고정됨 → 고정, 그룹 → 그 그룹, 태그 → 그 태그, 다가오는 일·Logbook·미분류 → 기본값 없음. 삽입 후 `selectedItemID`를 새 할 일로.
  - `enum PreviewData { static func makeContainer() -> ModelContainer }` — 시안의 그룹 3개(고객사 유지보수/파랑, 인턴 교육/주황, 신규 프로토타입/초록)와 할 일 5개, 하위 할 일, 태그, 메모를 메모리 저장소에 넣는다.

화면 규칙 (시안 기준):
- **RootView**: `NavigationSplitView` 3단, 사이드바 236·상세 360 고정 폭, `.preferredColorScheme(appearance.colorScheme)` (`@AppStorage("appearance")`), `AppState`는 `@State`로 만들어 `.environment`로 내려준다. `.NSCalendarDayChanged` 알림과 앱 활성화(`NSApplication.didBecomeActiveNotification`) 시 `refreshToday()`.
- **SidebarView** (바탕 `Theme.side`): 검색 자리(⌘K 표시, 계획 4 전까지 동작 없음) → 자동 목록 4개와 개수(Logbook은 개수 없음) → "그룹" 라벨과 그룹 목록(색 점·이름·미완료 개수, `order` 순) → 미분류(미완료가 있을 때만) → 태그 목록(태그가 있을 때만) → 하단 라이트/다크 세그먼트. 선택 항목은 `Theme.sel` 바탕.
- **TaskListView** (바탕 `Theme.bg`): 날짜(`M월 d일 EEEE`) + 목록 제목(28/600) + "새 할 일 ⌘N" 버튼(`Theme.accent`). 오늘 목록은 "고정됨"/"오늘 할 일" 두 구역으로 나눠 `Theme.card` 카드 안에. 다가오는 일은 `upcomingSections` 날짜별 구역. 하단 `ShortcutHintBar`(시안 하단 줄, 단축키는 mono 글꼴).
- **TaskRowView**: 체크 원(누르면 `completedAt = Date()`) · `PriorityBars`(막대 3개, 켜진 수 = 중요도, 없음이면 자리 비움) · 제목(`displayTitle`) · 둘째 줄 그룹 색 점·그룹명·`#태그` · 오른쪽 하위 진행률(`1/4`, mono, 하위가 있을 때만)과 마감 문구(`isImminent`면 semibold, 색은 `ink`). 선택된 줄은 `Theme.raise` 바탕 + `Theme.focusRing` 안쪽 2px 테두리.
- **DetailView** (바탕 `Theme.panel`): 그룹 색 점·그룹명, 제목 `TextField`(편집 가능), 언제 할지·마감·중요도·태그·상단 고정 줄(이 계획에서는 표시만), 하위 할 일 목록(표시만), 메모 `TextEditor`(편집 가능, `Theme.raise` 상자). 선택이 없으면 빈 상태 문구.
- **단축키 (이 계획 범위)**: ⌘N 새 할 일, ⌘1~⌘4 자동 목록 전환, ⌘⇧L 외관 전환. 메뉴 명령(`.commands`)으로 등록.

- [ ] **Step 1: 실패하는 테스트** — `@MainActor struct AppStateTests`

```swift
@Test func 같은_날에는_today가_바뀌지_않는다()      // today=12/2 09:00, refreshToday(now: 12/2 18:00) → today 그대로
@Test func 날이_바뀌면_today가_갱신된다()           // refreshToday(now: 12/3 00:01) → calendar.isDate(today, inSameDayAs: 12/3)
@Test func 오늘에서_만든_할일은_When이_오늘()         // sidebar=.smart(.today) → whenDate가 today와 같은 날, selectedItemID == 새 할 일
@Test func 그룹에서_만든_할일은_그_그룹에_속한다()
@Test func 고정됨에서_만든_할일은_고정된다()
```

- [ ] **Step 2: 실패 확인** — `-only-testing:ToDoDoTests/AppStateTests`
- [ ] **Step 3: `AppState`·`SidebarSelection` 구현 → 테스트 통과 확인**
- [ ] **Step 4: `PreviewData` 작성, 각 뷰를 위 규칙대로 구현.** 뷰마다 `#Preview`를 두고 `.modelContainer(PreviewData.makeContainer())`. `RootView`는 다크·라이트 프리뷰 둘 다.
- [ ] **Step 5: 프리뷰 확인** — Xcode MCP로 `RootView` 다크·라이트 프리뷰를 렌더링해 `docs/mockups/E-dark.png`·`E-light.png`와 나란히 비교. 배치·색·글자 크기가 다르면 고친다.
- [ ] **Step 6: 앱 실행 확인 (사용자와 함께)** — 실행해서: ⌘N으로 할 일 추가 → 상세에서 제목 입력 → 목록에 반영 / 체크 원 클릭 → 목록에서 빠지고 Logbook에 나타남 / ⌘1~4 전환 / ⌘⇧L 전환 / 앱 종료 후 재실행해도 데이터 유지
- [ ] **Step 7: 전체 테스트** — `xcodebuild -scheme ToDoDo -destination 'platform=macOS' test 2>&1 | tail -5`, Expected: `** TEST SUCCEEDED **`
- [ ] **Step 8: 커밋** — `git commit -m "feat: 3단 화면 뼈대(사이드바·목록·상세)와 추가·완료·편집"`
