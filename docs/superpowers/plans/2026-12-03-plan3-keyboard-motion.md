# 계획 3 — 조작감: 키보드 · 완료/삭제 되돌리기 · 모션

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 마우스 없이 목록 이동·완료·삭제·오늘로·마감·고정·그룹 이동을 끝내고, 완료·삭제는 몇 초간 되돌릴 수 있게 하며, 설계 문서의 모션 적용 지점을 튀김 없는 스프링으로 입힌다.

**Architecture:** 계획 1·2 구조를 따른다. 목록의 표시 순서(구역 나누기), ↑↓ 이동 규칙, 삭제 스냅숏/복원, 완료 되돌리기는 `Logic/`의 순수 함수와 `AppState` 메서드로 두고 테스트한다. 화면은 그 함수를 부른다. ↑↓·Space·⌘⌫는 목록에 포커스가 있을 때만 `.onKeyPress`로 받고(입력창 글자와 충돌 방지), ⌘T/⌘D/⌘P/⌘⇧M은 메뉴 명령(`Commands` + `FocusedValue`)으로 받는다. 상세 패널의 팝오버는 `AppState.detailPopover`로 바깥에서 열 수 있게 한다.

**Tech Stack:** Swift 5 모드(기본 액터 MainActor), SwiftUI, SwiftData, Swift Testing, macOS 26.0+. 외부 의존성 없음.

**Spec:** `docs/superpowers/specs/2026-12-02-todo-app-design.md` ("입력과 조작"의 단축키 표, "모션과 조작감") · 토큰: `docs/design-tokens.md` · 시안: `docs/mockups/E-Combined.html` (단축키 안내 줄) · 이전 계획: `docs/superpowers/plans/2026-12-02-plan2-editing.md`

## 범위

- **포함**:
  - 키보드: ↑↓ 이동, Space 완료/완료 취소, ⌘⌫ 삭제, ⌘T 오늘로, ⌘D 마감 팝오버, ⌘P 고정, ⌘⇧M 그룹 이동.
  - 제목 입력 후 ↩/Esc로 목록에 포커스 돌아오기.
  - 할 일 줄의 오른쪽 클릭 메뉴.
  - 완료·삭제 되돌리기 알림(하단, 5초).
  - 모션: 완료 줄 접힘, 개수 굴러가기, 태그 칩 등장, 라이트/다크 선택 표시 미끄러짐, 완료·내려놓기 햅틱.
  - 단축키 안내 줄 갱신.
- **제외 (다른 계획)**:
  - ⌘K/⌘F 검색, Quick Entry, 설정 (계획 4)
  - 알림, 성능 점검, .dmg (계획 5)
- **v1에서 하지 않음 (아래 확인 필요 3)**:
  - When/Deadline "두 날짜 사이 구간 강조": 기본 달력 대신 달력을 직접 그려야 해서 뺀다.
  - 팝오버 "자라나듯": macOS 기본 팝오버가 이미 누른 자리에서 펼쳐지므로 그대로 둔다.

## 실행 순서

- 브랜치: main에서 `feat/plan3-keyboard-motion`.
- 병렬 실행 순서:
  1. **작업 1 ‖ 2**: 1은 Logic과 TaskListView 구역 추출, 2는 Logic과 AppState로, 파일이 겹치지 않는다.
  2. **작업 3 ‖ 4**: 3은 TaskList 폴더와 새 알림 뷰, 4는 앱 메뉴·RootView·Detail 폴더다.
  3. **작업 5**: 모션과 햅틱. 여러 화면 파일을 만지므로 3·4 다음에 한다.
  4. **작업 6**: 마무리.

## Leo 확인 필요 (기본값으로 진행, 바꾸려면 실행 전에 알려 주기)

1. **삭제 단축키**: 목록에 포커스가 있을 때 ⌘⌫로 삭제한다. Finder와 같은 키다. 오른쪽 클릭 메뉴에도 "삭제"를 둔다. 맨 ⌫(Delete)는 실수로 누르기 쉬워 쓰지 않는다.
2. **되돌리기**: 완료나 삭제 직후 목록 아래에 "완료함/삭제함 · 되돌리기" 알림이 5초간 뜬다. 새 동작이 생기면 알림은 그 동작 것으로 바뀐다. ⌘Z에는 연결하지 않는다. ⌘Z는 입력창의 글자 되돌리기와 겹치기 때문이다.
3. **빼는 모션**: 날짜 구간 강조는 v1에서 하지 않는다. 팝오버는 시스템 기본 모션을 쓴다.
4. **완료한 줄**: 완료하면 바로 옅어지며 접힌다. 잠깐 남겨 두지 않으며, 되돌리기 알림이 완료를 알려 준다.
5. **삭제와 태그**: 할 일을 지울 때 그 할 일만 쓰던 태그도 함께 지운다. 계획 2의 "안 쓰는 태그 자동 삭제"와 같은 규칙이다. 되돌리면 같은 이름의 태그로 다시 붙인다.

## Global Constraints

- 최소 macOS 26.0. `.xcodeproj`(project.xcproj)는 직접 수정하지 않는다. 폴더 동기화라 파일만 만들면 된다.
- SwiftData 모델 속성을 바꾸지 않는다. 바꿔야 하면 멈추고 묻는다. 바꾸려면 SchemaV1 고정이 먼저 필요하다 (`Models/SchemaV1.swift` 주석).
- 색·글자·간격은 `docs/design-tokens.md` 값만 쓴다.
  - 강조색은 라벤더 `#5E6AD2`(`Theme.accent`) 하나뿐이다.
  - 그 외의 색은 그룹 색뿐이다.
  - 그림자는 팝오버와 떠 있는 되돌리기 알림에만 쓴다. 값은 시안의 팝오버 그림자와 같게 한다(`DateFieldButton` 참고).
- 모션:
  - `Motion.standard(reduceMotion:)`(.snappy 0.2초, 동작 줄이기면 nil)만 쓴다.
  - 애니메이션 중에도 키 입력을 막지 않는다.
  - 출렁이는 효과(bounce 등)는 쓰지 않는다.
  - 동작 줄이기가 켜져 있으면 이동·크기 변화 없이 즉시 바꾸거나 페이드로 바꾼다.
- 단축키 처리:
  - ↑↓·Space·⌘⌫는 목록에 포커스가 있을 때만 동작한다. 입력창에 커서가 있으면 그 키는 입력창의 것이다.
  - 선택된 할 일이 없으면 메뉴 명령(⌘T/⌘D/⌘P/⌘⇧M)은 비활성이다.
- 저장: 새로 만든 SwiftData 객체는 `persistentModelID`를 쓰기 전에 저장한다 (임시 ID). 편집 직후에는 `try? context.save()`를 한다.
- 코드 규칙:
  - `Models/`와 `Logic/`은 AppKit을 import하지 않는다.
  - 설계 문서에 없는 기능은 추가하지 않는다.
  - 낯선 Swift/SwiftUI 패턴에는 짧은 한국어 주석을 단다.
  - 커밋 메시지는 한국어로 쓴다.
- 테스트:
  - 스위트는 `@MainActor`다.
  - SwiftData 객체를 만드는 테스트는 컨테이너를 지역 변수로 붙잡는다: `let container = try AppSchema.makeContainer(inMemory: true); let context = container.mainContext`.
  - 날짜는 `ToDoDoTests/TestDates.swift`의 `testCalendar`(서울)와 `day(_:_:_:hour:)`를 쓴다.
- 테스트 명령: `xcodebuild -scheme ToDoDo -destination 'platform=macOS' -derivedDataPath build/DerivedData test -only-testing:ToDoDoTests 2>&1 | tail -20`
- 화면을 바꾸면 Xcode MCP `RenderPreview`로 프리뷰를 렌더링해 확인한다. 작업 트리(worktree)에서 일하는 구현자는 프리뷰를 남기기만 하고, 렌더링은 컨트롤러가 합친 뒤에 한다.

## Review Focus

1. **입력 중 단축키 충돌**: 제목·메모·태그·하위 할 일 입력창에서 Space·↑↓·⌘⌫를 누르면 글자 입력이나 커서 이동만 되어야 한다. 할 일이 완료되거나 삭제되면 안 된다. → 작업 3 (포커스 조건) + 작업 6 수동 확인.
2. **완료·삭제 후 선택이 사라짐**: Space나 ⌘⌫로 줄이 목록에서 빠지면 선택이 다음 줄로 옮겨 가야 한다. 다음 줄이 없으면 이전 줄, 그것도 없으면 선택 없음이다. 그래야 Space를 연달아 눌러 정리할 수 있다. → 작업 1 테스트.
3. **되돌리기가 다른 것을 되돌림**:
   - 완료 되돌리기는 그 할 일의 완료 시각이 그대로일 때만 미완료로 돌린다. 그 사이 사용자가 직접 바꿨다면 건드리지 않는다.
   - 삭제 되돌리기는 제목·메모·날짜·중요도·고정·그룹·태그·하위 할 일(순서·완료 포함)·만든 시각을 되살린다.
   - 그 사이 그룹이 지워졌으면 미분류로 되살린다.
   - → 작업 2 테스트.
4. **보이는 순서와 ↑↓ 순서가 다름**: 오늘 목록은 "고정됨"이 먼저, 다가오는 일은 날짜 묶음 순서다. ↓는 화면에 보이는 순서 그대로 내려가야 한다. → 작업 1 (구역 추출 후 같은 함수 사용) 테스트.
5. **⌘T 날짜에 시각이 섞임**: ⌘T로 정한 When은 그날 0시여야 한다. → 작업 2 테스트.

---

### Task 1: 목록 구역 추출과 ↑↓ 이동 규칙

**Files:**
- Create: `ToDoDo/Logic/TaskListSections.swift`, `ToDoDo/Logic/KeyboardNavigation.swift`
- Modify: `ToDoDo/Features/TaskList/TaskListView.swift`. 내부 `makeSections()`와 `ListSection`을 새 함수로 바꾼다. 화면 결과는 같아야 한다.
- Test: `ToDoDoTests/TaskListSectionsTests.swift`, `ToDoDoTests/KeyboardNavigationTests.swift`

**Interfaces:**
- Consumes: `ListRules`(`items(for:from:)`, `upcomingSections(from:)`, `items(in:from:)`, `items(tagged:from:)`), `SidebarSelection`, `DueText.detailWhen`
- Produces:
  - `struct TaskListSection: Identifiable { let id: String; let title: String?; let items: [TodoItem] }`
  - `enum TaskListSections`
    - `static func make(selection: SidebarSelection, items: [TodoItem], groups: [TodoGroup], tags: [TodoTag], rules: ListRules, dueText: DueText) -> [TaskListSection]`. 지금 `TaskListView.makeSections()`와 같은 결과를 낸다. 오늘은 "고정됨" 다음 "오늘 할 일", 다가오는 일은 날짜별이다. 빈 구역도 포함하고, 그리기에서 거른다.
    - `static func visibleOrder(_ sections: [TaskListSection]) -> [PersistentIdentifier]`. 구역 순서대로 펼친 ID다.
  - `enum KeyboardNavigation`
    - `static func next(after current: PersistentIdentifier?, in order: [PersistentIdentifier]) -> PersistentIdentifier?`. 선택이 없거나 목록에 없으면 첫 줄을 돌려준다. 마지막 줄이면 그대로 둔다. 목록이 비면 nil이다.
    - `static func previous(before current: PersistentIdentifier?, in order: [PersistentIdentifier]) -> PersistentIdentifier?`. 선택이 없거나 목록에 없으면 마지막 줄, 첫 줄이면 그대로다.
    - `static func selectionAfterRemoving(_ removed: PersistentIdentifier, from order: [PersistentIdentifier]) -> PersistentIdentifier?`. `order`는 빠지기 전 순서다. 다음 줄을 돌려주고, 없으면 이전 줄, 없으면 nil이다.

- [ ] **Step 1: 실패하는 테스트**

```swift
// TaskListSectionsTests (오늘 = day(2026,12,2))
@Test func 오늘은_고정됨_구역이_먼저()      // 고정 1개 + 일반 2개 → visibleOrder 첫 ID가 고정 항목, 구역 제목 ["고정됨","오늘 할 일"]
@Test func 다가오는_일은_날짜_묶음_순서()   // 12/5, 12/3 항목 → 구역 순서 12/3, 12/5, visibleOrder도 그 순서
@Test func 지워진_그룹_선택은_빈_목록()      // .group(없는 id) → 모든 구역 items 비어 있음
// KeyboardNavigationTests (ID는 저장한 TodoItem 세 개 a,b,c의 persistentModelID)
@Test func 아래로_선택없음이면_첫줄()        // next(after: nil, in: [a,b,c]) == a
@Test func 아래로_마지막이면_그대로()        // next(after: c, …) == c
@Test func 위로_선택없음이면_마지막줄()      // previous(before: nil, …) == c
@Test func 빠지면_다음줄_없으면_이전줄()     // selectionAfterRemoving(b, [a,b,c]) == c; (c, [a,b,c]) == b; (a, [a]) == nil
@Test func 빈_목록은_nil()                   // next(after: nil, in: []) == nil
```

- [ ] **Step 2: 실행해 실패 확인** (`cannot find 'TaskListSections' in scope`)
- [ ] **Step 3: 구현.** `TaskListView`는 `TaskListSections.make(...)`를 쓰고 내부 구역 코드를 지운다. 화면은 그대로다.
- [ ] **Step 4: 전체 테스트 통과 확인, `TaskListView` 프리뷰가 컴파일되는지 확인**
- [ ] **Step 5: 커밋** `feat: 목록 구역 규칙 추출과 위아래 이동 규칙`

### Task 2: 완료·삭제 되돌리기와 할 일 동작 규칙

**Files:**
- Create: `ToDoDo/Logic/ItemDeletion.swift`, `ToDoDo/Logic/ItemActions.swift`
- Modify: `ToDoDo/Features/Shell/AppState.swift`
- Test: `ToDoDoTests/ItemDeletionTests.swift`, `ToDoDoTests/ItemActionsTests.swift`, `ToDoDoTests/AppStateTests.swift`

**Interfaces:**
- Consumes: `TagEditing.addTag(named:to:existing:in:)`, `QuickDate`, `SubtaskEditing`
- Produces:
  - `struct ItemSnapshot`. 값만 담는다. 담는 것:
    - title, notes, whenDate, deadline, priorityRaw, isPinned, createdAt, completedAt
    - groupID: `PersistentIdentifier?`
    - tagNames: `[String]`
    - subtasks: `[(title: String, isDone: Bool, order: Int)]`. 튜플 대신 작은 struct여도 된다.
  - `enum ItemDeletion`
    - `static func delete(_ item: TodoItem, in context: ModelContext) -> ItemSnapshot`. 스냅숏을 뜬 뒤 할 일을 지운다. 하위 할 일은 cascade로 함께 지워진다. 그 할 일만 쓰던 태그도 지운다. 저장한다.
    - `static func restore(_ snapshot: ItemSnapshot, groups: [TodoGroup], in context: ModelContext) -> TodoItem`. 새 할 일을 만들고 값을 복사한다.
      - 그룹은 `groups`에서 ID로 찾고, 없으면 nil(미분류)이다.
      - 태그는 그때 저장소에서 새로 읽은 목록으로 `TagEditing.addTag` 한다.
      - 하위 할 일은 같은 순서·완료로 다시 만든다.
      - 저장 후 돌려준다.
  - `enum ItemActions`
    - `static func toggleComplete(_ item: TodoItem, now: Date) -> Date?`. 미완료면 `completedAt = now`로 바꾸고 now를 돌려준다. 완료면 nil로 바꾸고 nil을 돌려준다.
    - `static func undoComplete(_ item: TodoItem, stamp: Date)`. `item.completedAt == stamp`일 때만 nil로 바꾼다.
    - `static func sendToToday(_ item: TodoItem, today: Date, calendar: Calendar)`. `whenDate = QuickDate.today.date(...)`다.
    - `static func togglePin(_ item: TodoItem)`
  - `AppState` 추가
    - `enum UndoToast: Equatable { case completed(itemID: PersistentIdentifier, stamp: Date); case deleted(ItemSnapshot) }`. `ItemSnapshot`이 Equatable이 아니면 `id: UUID`를 둔 struct로 감싸도 된다.
    - `var undoToast: UndoToast?`
    - `var listFocusRequest: Int`. 값이 바뀌면 목록이 포커스를 가져간다(작업 3).
    - `func requestListFocus()`
    - `enum DetailPopover { case deadline, group }`와 `var detailPopover: DetailPopover?`. 작업 4가 열고 닫는다.
    - `func toggleComplete(_ item: TodoItem, order: [PersistentIdentifier], in context: ModelContext)`. `ItemActions.toggleComplete` 후 저장한다.
      - 완료가 되면 `undoToast = .completed`로 둔다.
      - 그 줄이 선택돼 있었으면 선택을 다음 줄로 옮긴다. 완료 취소(Logbook에서)도 목록에서 빠지므로 같은 규칙을 쓴다. 다음 선택 계산은 아래 "작업 1과의 접점"대로 한다.
    - `func delete(_ item: TodoItem, order: [PersistentIdentifier], groups: [TodoGroup], in context: ModelContext)`. 선택을 옮기고 `ItemDeletion.delete`를 부른 뒤 `undoToast = .deleted(snapshot)`로 둔다.
    - `func undo(groups: [TodoGroup], in context: ModelContext)`.
      - `.completed`: ID로 할 일을 찾아 `undoComplete` 하고 저장한다.
      - `.deleted`: `restore` 후 `selectedItemID`를 새 할 일로 둔다.
      - 어느 쪽이든 끝나면 `undoToast = nil`이다.
    - `func sendToToday(_ item:in:)`, `func togglePin(_ item:in:)`. 바꾼 뒤 저장한다.
- **작업 1과의 접점**: 다음 선택 계산은 private 함수 `nextSelection(removing:from:)`으로 이 파일에 둔다. 규칙은 다음 줄, 없으면 이전 줄, 없으면 nil이다. 작업 1·2가 합쳐진 뒤 작업 3 구현자가 `KeyboardNavigation.selectionAfterRemoving`으로 바꾸고 private 함수를 지운다.

- [ ] **Step 1: 실패하는 테스트**

```swift
// ItemDeletionTests
@Test func 삭제_후_되살리면_모든_값이_같다()   // 제목·메모·When·마감·중요도·고정·만든 시각·완료 시각·그룹·태그 2개·하위 3개(순서·완료) 비교
@Test func 그룹이_지워졌으면_미분류로_되살림() // delete → 그룹 삭제 → restore(groups: []) → group == nil
@Test func 혼자_쓰던_태그는_삭제_후_되살리면_다시_생김() // 태그 fetch 개수 1 → delete 후 0 → restore 후 1, 이름 같음
@Test func 다른_할_일도_쓰는_태그는_남는다()
// ItemActionsTests
@Test func 완료_토글은_시각을_돌려준다()       // 미완료 → stamp == now, 다시 → nil
@Test func 완료_되돌리기는_시각이_같을_때만()  // stamp 뒤에 completedAt을 다른 값으로 바꾸면 undoComplete가 건드리지 않음
@Test func 오늘로는_그날_0시()                 // today = day(2026,12,2,hour:23) → whenDate == startOfDay
// AppStateTests
@Test func 완료하면_되돌리기_알림과_다음_선택() // order [a,b,c], b 선택 → toggleComplete(b) → selectedItemID == c, undoToast == .completed(b, stamp)
@Test func 되돌리기는_완료를_취소한다()         // undo → b.completedAt == nil, undoToast == nil
@Test func 삭제를_되돌리면_새_할_일이_선택된다() // delete(b) → undo → selectedItemID == 되살린 할 일 ID, 제목 같음
```

- [ ] **Step 2: 실행해 실패 확인**
- [ ] **Step 3: 구현**
- [ ] **Step 4: 전체 테스트 통과 확인**
- [ ] **Step 5: 커밋** `feat: 완료·삭제 되돌리기와 할 일 동작 규칙`

### Task 3: 목록 키보드 조작 · 되돌리기 알림 · 오른쪽 클릭 메뉴

**Files:**
- Create: `ToDoDo/Features/TaskList/UndoToastView.swift`
- Modify:
  - `ToDoDo/Features/TaskList/TaskListView.swift`
  - `ToDoDo/Features/TaskList/TaskRowView.swift`
  - `ToDoDo/Features/TaskList/ShortcutHintBar.swift`
  - `ToDoDo/Features/Shell/AppState.swift`: private `nextSelection`을 `KeyboardNavigation.selectionAfterRemoving`으로 바꾸는 것만 한다.

**Interfaces:**
- Consumes:
  - 작업 1: `TaskListSections.make`, `visibleOrder`, `KeyboardNavigation`
  - 작업 2: `AppState.toggleComplete/delete/undo/sendToToday/togglePin/undoToast/listFocusRequest`
- Produces: 없음 (화면)

**동작:**
- **목록 포커스**
  - 목록(카드를 감싼 ScrollView)에 `.focusable()`과 `@FocusState`를 둔다.
  - 줄을 클릭하면 선택하고 목록에 포커스를 준다.
  - `appState.listFocusRequest`가 바뀌면 포커스를 가져온다.
  - 포커스 테두리는 시스템 링 대신 그리지 않는다(`.focusEffectDisabled()`). 선택된 줄의 기존 테두리가 표시 역할을 한다.
- **키**: `.onKeyPress`로 받는다. 처리한 키는 `.handled`, 나머지는 `.ignored`.
  - ↑↓: `KeyboardNavigation`으로 선택을 옮기고, 선택한 줄이 보이도록 스크롤한다(`ScrollViewReader.scrollTo`).
  - Space: 선택한 할 일의 완료를 토글한다.
  - ⌘⌫: 선택한 할 일을 삭제한다.
- **줄 오른쪽 클릭**: `.contextMenu`에 다음 항목을 둔다. 메뉴 단축키 표시는 시스템이 그리게 둔다.
  - "완료" 또는 "완료 취소"
  - "오늘로"
  - "고정" 또는 "고정 해제"
  - 구분선
  - "삭제"
- **체크 원**: `TaskRowView`의 체크 원도 `appState.toggleComplete`를 쓴다. 그래야 되돌리기 알림과 선택 이동이 같다. `order`는 부모가 넘긴다.
- **되돌리기 알림 (`UndoToastView`)**
  - 위치: 목록 아래, 안내 줄 위 가운데에 떠 있다.
  - 모양: `Theme.pop` 배경, `Theme.line` 테두리, `Metrics.radiusControl`, 팝오버 그림자.
  - 내용: 왼쪽에 "완료함" 또는 "삭제함"(`Typography.sidebarItem`, `Theme.ink`), 오른쪽에 "되돌리기" 버튼(`Theme.accent` 글자).
  - 5초 뒤 사라진다. `.task(id:)`에서 `try? await Task.sleep(for: .seconds(5))` 후 같은 알림이면 nil로 둔다.
  - 등장과 퇴장은 `Motion.standard`의 `.opacity`와 `.move(edge: .bottom)`이고, 동작 줄이기면 opacity만 쓴다.
  - 알림이 떠 있어도 키 입력을 막지 않는다.
- **안내 줄**: 시안 순서로 "Space 완료 · ⌘T 오늘로 · ⌘D 마감 · ⌘P 고정 · ⌘⇧L 테마 전환"을 보인다. Quick Entry는 계획 4에서 추가한다.

- [ ] **Step 1:** `AppState`의 private 다음-선택 함수를 `KeyboardNavigation.selectionAfterRemoving`으로 바꾼다. 전체 테스트 통과 확인.
- [ ] **Step 2:** 목록 포커스와 키 처리, 스크롤 따라가기, 줄 클릭 시 포커스.
- [ ] **Step 3:** 오른쪽 클릭 메뉴와 체크 원 연결.
- [ ] **Step 4:** `UndoToastView`(프리뷰: 완료함/삭제함 다크·라이트)와 목록에 붙이기, 안내 줄 갱신.
- [ ] **Step 5:** 빌드·전체 테스트 통과, 렌더할 프리뷰 목록을 보고서에 적기.
- [ ] **Step 6: 커밋** `feat: 목록 키보드 조작과 되돌리기 알림`

### Task 4: 메뉴 단축키 ⌘T·⌘D·⌘P·⌘⇧M과 상세 패널 포커스 흐름

**Files:**
- Modify:
  - `ToDoDo/ToDoDoApp.swift` (`ShellCommands`)
  - `ToDoDo/Features/Shell/RootView.swift` (`ShellActions`)
  - `ToDoDo/Features/Detail/DetailView.swift`
  - `ToDoDo/Features/Detail/DateFieldButton.swift`
  - `ToDoDo/Features/Detail/GroupPickerButton.swift`

**Interfaces:**
- Consumes: 작업 2의 `AppState.sendToToday/togglePin/detailPopover/requestListFocus`, `selectedItemID`
- Produces: 없음

**동작:**
- **메뉴 명령**
  - `ShellActions`에 `hasSelection: Bool`, `sendToToday`, `editDeadline`, `togglePin`, `moveToGroup`를 더한다.
  - RootView는 선택된 할 일을 `modelContext.model(for: id)`로 찾는다. 찾지 못하면 nil로 다룬다.
  - 단축키는 "할 일" 메뉴(`CommandMenu("할 일")`)에 둔다.
    - ⌘T 오늘로, ⌘D 마감 정하기, ⌘P 고정, ⌘⇧M 그룹 이동
    - 선택이 없으면 모두 비활성이다.
  - ⌘P가 시스템 "프린트"와 겹치면 기본 인쇄 명령을 `CommandGroup(replacing: .printItem) {}`로 비운다. ⌘T가 "서체 보기"와 겹치는지도 확인하고, 겹치면 같은 방식으로 비운다. 무엇을 비웠는지 보고서에 적는다.
- **⌘D**: `appState.detailPopover = .deadline`.
  - `DateFieldButton`은 `isPresented`를 바깥에서 받을 수 있게 바꾼다. `@Binding`을 받는 init을 더하고, 기존 사용은 내부 State로 유지한다.
  - 상세의 마감 필드는 `detailPopover == .deadline`일 때 열린다. 닫히면 nil로 둔다.
- **⌘⇧M**: `appState.detailPopover = .group`.
  - `GroupPickerButton`을 `Menu`에서 팝오버로 바꾼다. 팝오버에는 "미분류"와 그룹 목록이 색 점과 이름으로 나온다. 계획 2의 "✓ 이름" 판정은 이것으로 해소된다.
  - 현재 그룹에는 `Theme.sel` 배경을 깐다.
  - ↑↓로 고르고 ↩로 정하며, Esc나 바깥 클릭으로 닫는다. 클릭으로도 고른다.
  - 정하면 저장하고 닫는다.
- **제목 포커스 흐름**
  - 상세 제목 입력에서 ↩: 편집을 끝내고 `appState.requestListFocus()`를 부른다.
  - Esc(`.onExitCommand`): 같다.
  - ⌘N으로 만든 새 할 일은 지금처럼 제목에 커서가 간다. 제목을 쓰고 ↩ 하면 바로 ↑↓·Space를 쓸 수 있다.
  - 팝오버가 닫히면 `requestListFocus()`를 부른다.

- [ ] **Step 1:** `ShellActions`와 메뉴 명령. 시스템 단축키 충돌을 확인하고 정리한다.
- [ ] **Step 2:** `DateFieldButton` 바깥 열기와 ⌘D.
- [ ] **Step 3:** `GroupPickerButton` 팝오버와 키보드 선택, ⌘⇧M.
- [ ] **Step 4:** 제목 ↩/Esc와 팝오버 닫힘 시 목록 포커스 요청.
- [ ] **Step 5:** 빌드·전체 테스트 통과, 프리뷰 목록을 보고서에 적기.
- [ ] **Step 6: 커밋** `feat: 할 일 메뉴 단축키와 상세 패널 포커스 흐름`

### Task 5: 모션과 햅틱

**Files:**
- Create: `ToDoDo/Design/Haptics.swift`
- Modify:
  - `ToDoDo/Features/TaskList/TaskListView.swift`
  - `ToDoDo/Features/TaskList/TaskRowView.swift`
  - `ToDoDo/Features/TaskList/ShortcutHintBar.swift`
  - `ToDoDo/Features/Sidebar/SidebarView.swift`
  - `ToDoDo/Features/Sidebar/GroupRow.swift`
  - `ToDoDo/Features/Detail/TagEditor.swift`
  - `ToDoDo/Features/Detail/SubtaskEditor.swift`

**Interfaces:**
- Produces: `enum Haptics { static func tap() }`. `NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)`를 쓰고, 트랙패드가 없으면 아무 일도 없다.

**적용 지점 (설계 문서 "적용 지점" 표):**
| 순간 | 구현 |
|---|---|
| 할 일 완료 | 체크 원 채움에 `Theme.onAccent` 체크 표시(`checkmark` SF Symbol, 굵기 bold, 8pt)를 `.transition(.opacity.combined(with: .scale(0.8)))`로 보인다. 빠지는 줄은 `.transition(.opacity)`이고, 목록 높이 변화는 `Motion.standard`가 맡는다. `Haptics.tap()` |
| 개수 변화 | 사이드바 개수, 줄의 하위 진행률 "1/4", 안내 줄 "완료 N개"에 `.contentTransition(.numericText())`를 둔다. 값 변화는 `Motion.standard`로 감싼다 |
| 태그 입력 | 새 칩에 `.transition(.opacity.combined(with: .scale(0.9)))`를 둔다 |
| 라이트/다크 전환 | 사이드바 하단 세그먼트의 켜진 배경을 `matchedGeometryEffect`로 미끄러지게 한다 |
| 드래그 내려놓기 | 그룹·하위 할 일 순서를 바꾸면 `Haptics.tap()` |

- 동작 줄이기가 켜져 있으면 scale과 미끄러짐 없이 `Motion.standard`의 nil(즉시)로 바꾼다. opacity만 남겨도 된다.
- 출렁이는 효과(`.bounce`, `.spring` 큰 반동)는 쓰지 않는다.

- [ ] **Step 1:** `Haptics`와 완료 모션.
- [ ] **Step 2:** 개수 굴러가기.
- [ ] **Step 3:** 태그 칩, 라이트/다크 세그먼트, 내려놓기 햅틱.
- [ ] **Step 4:** 빌드·전체 테스트 통과, 프리뷰 목록을 보고서에 적기.
- [ ] **Step 5: 커밋** `feat: 완료·개수·태그·테마 전환 모션과 햅틱`

### Task 6: 마무리 확인

- [ ] 전체 테스트와 빌드를 통과시킨다.
- [ ] 컨트롤러가 `TaskListView`, `UndoToastView`, `GroupPickerButton` 팝오버, `RootView` 다크·라이트를 렌더링한다.
- [ ] Leo와 앱에서 직접 확인한다.
  - Review Focus 1~5
  - 마우스 없이 하루치 정리: ⌘N → 제목 → ↩ → ↓ → Space → ⌘T → ⌘D → ⌘⇧M
  - 동작 줄이기 켜고 한 번 더

### Task 7: 할 일을 사이드바 그룹으로 끌어 옮기기 (Leo 요청, 최종 리뷰 뒤 추가)

**Files:**
- Create: `ToDoDo/Logic/ItemDrag.swift`: 끌기 문자열(`"todo-item:"` + 영구 식별자 JSON). `GroupDrag`와 같은 방식이다.
- Modify: `ToDoDo/Logic/ItemActions.swift`: `moveToGroup(_ item: TodoItem, to group: TodoGroup?) -> Bool`. 이미 그 그룹이면 false를 돌려주고 아무것도 바꾸지 않는다.
- Modify: `ToDoDo/Features/TaskList/TaskRowView.swift`: 줄에 `.draggable(ItemDrag.payload(for:))`와 끌기 미리보기를 붙인다.
- Modify: `ToDoDo/Features/Sidebar/SidebarView.swift`: 그룹 줄 `.dropDestination`이 그룹 문자열이면 순서를 바꾸고, 할 일 문자열이면 그룹을 옮긴다. 옮기면 저장하고 `Haptics.tap()`을 부른다.
- Test: `ToDoDoTests/ItemDragTests.swift`, `ItemActionsTests` 추가분

**동작:**
- 할 일 줄을 그룹 줄 위로 끌면 그 그룹 줄에 기존과 같은 강조 테두리가 보인다. 놓으면 할 일의 그룹이 바뀐다.
- 같은 그룹에 놓으면 아무 일도 없다.
- 오늘·다가오는 일 같은 스마트 목록에는 놓을 수 없다.
- 그룹 순서를 바꾸는 끌기는 그대로 동작한다.
- 선택은 그룹 팝오버로 옮길 때와 똑같이 처리하고, 따로 바꾸지 않는다.

**Tests:**
- `payload → id` 왕복
- 그룹 문자열은 `ItemDrag.id`에서 nil이 된다
- `moveToGroup`: 다른 그룹이면 true를 돌려주고 그룹이 바뀐다. 같은 그룹이면 false를 돌려준다.
