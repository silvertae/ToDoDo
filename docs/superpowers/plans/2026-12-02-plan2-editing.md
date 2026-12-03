# 계획 2 — 편집: 상세 패널 전체 편집 · 그룹 관리

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 상세 패널에서 When·마감·중요도·태그·고정·그룹·하위 할 일을 모두 편집하고, 사이드바에서 그룹을 추가·이름 변경·색 변경·순서 변경·삭제할 수 있게 한다.

**Architecture:** 계획 1의 구조를 그대로 따른다. 편집 규칙(태그 이름 정리·재사용, 하위 할 일 추가·정리, 순서 다시 매기기, 새 그룹 기본값, 날짜 정규화, 사라진 선택 되돌리기)은 `Logic/`과 `AppState`의 함수로 두고 테스트한다. 화면은 그 함수를 부르기만 한다. 날짜 선택은 기본 `DatePicker(.graphical)`이 든 팝오버, 순서 변경은 `.draggable`/`.dropDestination`을 쓴다. 팝오버·드래그의 모션 다듬기는 계획 3.

**Tech Stack:** Swift 5 모드(기본 액터 MainActor), SwiftUI, SwiftData, Swift Testing, macOS 26.0+. 외부 의존성 없음.

**Spec:** `docs/superpowers/specs/2026-12-02-todo-app-design.md` · 토큰: `docs/design-tokens.md` · 시안: `docs/mockups/E-dark.png`, `E-light.png`, `E-dark-group-color.png`, `E-Combined.html` · 이전 계획: `docs/superpowers/plans/2026-12-02-plan1-foundation.md`

## 범위

- **포함**: SwiftData 스키마 버전(V1) 도입 · When/마감 선택 · 중요도 · 고정 토글 · 소속 그룹 변경 · 태그 추가/제거(새 태그 자동 생성, 안 쓰는 태그 자동 삭제) · 하위 할 일 추가/완료/이름 변경/삭제/드래그 순서 · 그룹 추가/이름 변경/색 변경/드래그 순서/삭제 · ⌘N 기본값 보완.
- **제외 (다른 계획)**: 할 일 삭제와 되돌리기, ↑↓·Space·⌘T/⌘D/⌘P/⌘⇧M 단축키, 팝오버·드래그 모션과 햅틱(계획 3) · 검색, Quick Entry, 설정(계획 4) · 알림(계획 5). 태그 이름 변경·삭제 화면은 설계 문서에 없으므로 만들지 않는다.

## 실행 순서

- 브랜치: 계획 1이 main에 합쳐졌으면 main에서, 아니면 `feat/plan1-foundation`에서 `feat/plan2-editing`을 만든다.
- 병렬: **작업 1 ‖ 2 ‖ 3** (서로 다른 파일) → **작업 4 ‖ 6** (상세 / 사이드바·RootView) → **작업 5** (작업 4의 DetailView와 작업 6의 RootView 훅 이후) → **작업 7**.

## Leo 확인 필요 (기본값으로 진행, 바꾸려면 실행 전에 알려 주기)

- **⌘N 기본값**: 다가오는 일에서 만들면 When = 내일. Logbook에서 만들면 사이드바를 "오늘"로 바꾸고 When = 오늘. 미분류에서 만들면 기본값 없음(미분류 목록에 바로 보임). 이유: 계획 1에서는 다가오는 일·Logbook에서 만든 할 일이 그 목록에 보이지 않았다.
- **마감이 When보다 이른 경우**: 막지 않고 그대로 저장한다 (경고 없음).
- **하위 할 일 이름을 지우면**: 그 하위 할 일을 삭제한다.

## Global Constraints

- 최소 macOS 26.0. `.xcodeproj`(project.xcproj)는 직접 수정하지 않는다 (폴더 동기화라 파일만 만들면 된다).
- SwiftData 모델은 CloudKit 제약을 따른다: 모든 속성은 선택적이거나 기본값 보유, `@Attribute(.unique)` 금지, 관계는 선택적이고 역관계 명시. 이 계획은 모델 속성을 바꾸지 않는다.
- 색·글자·간격은 `docs/design-tokens.md` 값만 쓴다. 앱 강조색은 라벤더 `#5E6AD2` 하나(버튼·선택 테두리·토글). 그 외의 색은 그룹 색뿐. 그림자는 팝오버에만.
- 그룹 색 팔레트 8가지: 라벤더 #5E6AD2, 파랑 #4C8DFF, 청록 #2FB5C9, 초록 #3FB97A, 노랑 #E0B23A, 주황 #F2A33A, 빨강 #E5534B, 보라 #C266D9 (`GroupColor`).
- 중요도 4단계: 없음·낮음·보통·높음 (`Priority`). When과 Deadline은 날짜만 갖고 둘 다 비워 둘 수 있다.
- 그룹은 한 단계, 하위 할 일도 한 단계. 그룹(사이드바)과 하위 할 일만 드래그로 순서를 바꾼다. 할 일은 수동 정렬 없음.
- 모션은 `Motion.standard(reduceMotion:)`(.snappy 0.2초, 동작 줄이기면 없음)만 쓰고 입력을 막지 않는다.
- `Models/`와 `Logic/`은 AppKit을 import하지 않는다. 설계 문서에 없는 기능은 추가하지 않는다. 낯선 Swift/SwiftUI 패턴에 짧은 한국어 주석. 커밋 메시지 한국어.
- 테스트: 스위트는 `@MainActor`. SwiftData 객체를 만드는 테스트는 컨테이너를 지역 변수로 붙잡는다(`let container = try AppSchema.makeContainer(inMemory: true); let context = container.mainContext`). 날짜는 `ToDoDoTests/TestDates.swift`의 `testCalendar`(서울)와 `day(_:_:_:hour:)`를 쓴다.
- 테스트 명령: `xcodebuild -scheme ToDoDo -destination 'platform=macOS' -derivedDataPath build/DerivedData test -only-testing:ToDoDoTests 2>&1 | tail -20`
- 화면을 바꾸면 Xcode MCP `RenderPreview`로 프리뷰를 렌더링해 확인한다.

## Review Focus

1. **대소문자·`#`·공백만 다른 태그 입력** (`#배포`, ` 배포 `, `UI`/`ui`): 기존 태그를 재사용하고 같은 할 일에 중복으로 붙지 않아야 한다. → 작업 2 테스트.
2. **할 일에서 마지막으로 쓰이던 태그를 뗌**: 그 태그는 사이드바에서 사라지고, 사이드바에서 그 태그를 보고 있었다면 "오늘"로 돌아가야 한다. → 작업 2(고아 태그 삭제) + 작업 3(`validateSidebar`) 테스트.
3. **사이드바에서 선택 중인 그룹을 삭제**: 화면이 깨지지 않고 "오늘"로 돌아가며, 그 그룹의 할 일은 미분류에 남아야 한다. → 작업 3 테스트 + 작업 6 수동 확인.
4. **이름을 빈칸으로 바꿈**: 그룹은 이전 이름을 유지하고, 하위 할 일은 삭제된다. 빈 제목의 하위 할 일 추가는 무시한다. → 작업 2·3 테스트.
5. **달력에서 고른 날짜에 시각이 섞임** (예: 23:30에 선택): 저장값은 그날의 시작(0시)이어야 하고, 오늘/다가오는 일 분류와 D-day가 흔들리지 않아야 한다. → 작업 3 테스트.

---

### Task 1: 스키마 버전 V1 도입

모델을 바꾸기 전에 버전을 붙여 두어, 이후 모델 변경 때 마이그레이션 단계를 추가할 수 있게 한다. 기존 저장소는 그대로 열려야 한다.

**Files:**
- Create: `ToDoDo/Models/SchemaV1.swift`, `ToDoDo/Models/MigrationPlan.swift`
- Modify: `ToDoDo/Models/AppSchema.swift`
- Test: `ToDoDoTests/ModelTests.swift`

**Interfaces:**
- Produces:
  - `enum SchemaV1: VersionedSchema { static var versionIdentifier: Schema.Version { .init(1, 0, 0) }; static var models: [any PersistentModel.Type] }` — 기존 최상위 모델 4개(TodoGroup, TodoItem, Subtask, TodoTag)를 그대로 나열한다 (V1은 현재 모델 자체를 가리킨다).
  - `enum AppMigrationPlan: SchemaMigrationPlan { static var schemas: [any VersionedSchema.Type] { [SchemaV1.self] }; static var stages: [MigrationStage] { [] } }`
  - `AppSchema.makeContainer(inMemory:)`는 `Schema(versionedSchema: SchemaV1.self)`와 `migrationPlan: AppMigrationPlan.self`로 컨테이너를 만든다. `AppSchema.models`는 `SchemaV1.models`를 돌려준다.

- [ ] **Step 1: 실패하는 테스트** — `ModelTests`에 추가

```swift
@Test func 스키마_버전은_1_0_0() {
    #expect(SchemaV1.versionIdentifier == Schema.Version(1, 0, 0))
    #expect(AppMigrationPlan.schemas.count == 1)
}
@Test func 디스크_저장소를_다시_열어도_데이터가_남는다() throws {
    // 임시 폴더 URL로 디스크 컨테이너를 만들고 그룹 1개 저장 → 컨테이너 해제 → 같은 URL로 다시 열어 fetch 개수 1
}
```
두 번째 테스트를 위해 `AppSchema.makeContainer(url: URL) throws -> ModelContainer`(디스크, 지정 경로)를 추가한다. 앱은 기존 `makeContainer(inMemory: false)`(기본 경로)를 그대로 쓴다.

- [ ] **Step 2: 실패 확인** — `-only-testing:ToDoDoTests/ModelTests`, Expected: 컴파일 실패
- [ ] **Step 3: 구현** — `VersionedSchema`, `SchemaMigrationPlan`에 한국어 주석(왜 미리 두는지)
- [ ] **Step 4: 전체 테스트 통과 확인 + 앱 실행해 기존 데이터가 그대로 보이는지 확인** (Xcode MCP `RunProject` 후 `GetConsoleOutput`에 SwiftData 오류가 없는지)
- [ ] **Step 5: 커밋** — `git commit -m "feat: SwiftData 스키마 버전 V1과 마이그레이션 계획 추가"`

---

### Task 2: 태그·하위 할 일·순서 편집 규칙

**Files:**
- Create: `ToDoDo/Logic/TagEditing.swift`, `ToDoDo/Logic/SubtaskEditing.swift`, `ToDoDo/Logic/Reorder.swift`
- Modify: `ToDoDo/Models/Subtask.swift`, `ToDoDo/Models/TodoGroup.swift` (`Orderable` 채택만), `ToDoDo/Models/TodoItem.swift` (`sortedTags` 정렬만)
- Test: `ToDoDoTests/TagEditingTests.swift`, `ToDoDoTests/SubtaskEditingTests.swift`, `ToDoDoTests/ReorderTests.swift`

**Interfaces:**
- Produces:
  - `enum TagEditing`
    - `static func normalizedName(_ raw: String) -> String?` — 앞뒤 공백 제거, 앞쪽 `#` 모두 제거, 다시 공백 제거. 비면 `nil`.
    - `static func addTag(named raw: String, to item: TodoItem, existing: [TodoTag], in context: ModelContext) -> TodoTag?` — 이름 정리 → `existing`에서 대소문자 무시(`localizedCaseInsensitiveCompare == .orderedSame`)로 찾고 없으면 새로 만들어 insert. 이미 붙어 있으면 다시 붙이지 않는다. 붙인(또는 이미 붙어 있던) 태그를 돌려주고, 이름이 비면 `nil`.
    - `static func removeTag(_ tag: TodoTag, from item: TodoItem, in context: ModelContext)` — 떼어 낸 뒤 그 태그를 쓰는 할 일이 하나도 없으면 태그를 삭제한다.
  - `enum SubtaskEditing`
    - `static func add(title raw: String, to item: TodoItem, in context: ModelContext) -> Subtask?` — 공백뿐이면 `nil`. `order` = 기존 최대값 + 1 (없으면 0).
    - `static func rename(_ subtask: Subtask, to raw: String, in context: ModelContext)` — 공백뿐이면 삭제, 아니면 앞뒤 공백을 뺀 이름으로.
  - `protocol Orderable: AnyObject { var order: Int { get set } }` (`ToDoDo/Logic/Reorder.swift`), `Subtask`·`TodoGroup`이 채택(각 모델 파일에 `extension X: Orderable {}`).
  - `enum Reorder { static func move<T: Orderable>(_ items: [T], fromOffsets: IndexSet, toOffset: Int) }` — `Array.move(fromOffsets:toOffset:)`와 같은 의미로 옮긴 뒤 `order`를 0부터 차례로 다시 매긴다.
  - `TodoItem.sortedTags`는 `localizedStandardCompare`로 정렬 (계획 1 리뷰 미뤄 둔 항목).

- [ ] **Step 1: 실패하는 테스트**

```swift
// TagEditingTests
#expect(TagEditing.normalizedName("  ##배포 ") == "배포")
#expect(TagEditing.normalizedName(" # ") == nil)
@Test func 대소문자가_달라도_기존_태그를_재사용한다()   // 기존 "UI" + 입력 "ui" → 태그 개수 1, item.tags 이름 ["UI"]
@Test func 같은_태그를_두번_붙이지_않는다()             // "배포" 두 번 → item.tags.count == 1
@Test func 새_이름이면_태그를_만든다()                  // fetch(TodoTag) 개수 1 → 2
@Test func 마지막으로_쓰이던_태그를_떼면_태그가_지워진다() // save 후 fetch(TodoTag) 개수 0
@Test func 다른_할일이_쓰는_태그는_남는다()
// SubtaskEditingTests
@Test func 빈_제목은_추가하지_않는다()                  // add("  ") == nil, subtasks 0
@Test func 추가하면_맨_뒤_순서()                        // 기존 order 0,1 → 새 order 2
@Test func 이름을_비우면_하위_할일이_지워진다()          // save 후 fetch(Subtask) 0
@Test func 이름_변경은_앞뒤_공백을_뺀다()
// ReorderTests
@Test func 세번째를_맨_앞으로()                         // 그룹 A0 B1 C2 → move(fromOffsets:[2], toOffset:0) → 이름 순 [C,A,B], order [0,1,2]
@Test func 첫번째를_맨_뒤로()                           // move([0], toOffset: 3) → [B,C,A]
```

- [ ] **Step 2: 실패 확인** — `-only-testing:ToDoDoTests/TagEditingTests -only-testing:ToDoDoTests/SubtaskEditingTests -only-testing:ToDoDoTests/ReorderTests`
- [ ] **Step 3: 구현**
- [ ] **Step 4: 전체 테스트 통과 확인**
- [ ] **Step 5: 커밋** — `git commit -m "feat: 태그·하위 할 일·순서 편집 규칙 추가"`

---

### Task 3: 그룹·날짜 편집 규칙과 선택 상태 보완

**Files:**
- Create: `ToDoDo/Logic/GroupEditing.swift`, `ToDoDo/Logic/QuickDate.swift`
- Modify: `ToDoDo/Features/Shell/AppState.swift`
- Test: `ToDoDoTests/GroupEditingTests.swift`, `ToDoDoTests/QuickDateTests.swift`, `ToDoDoTests/AppStateTests.swift`

**Interfaces:**
- Produces:
  - `enum GroupEditing`
    - `static func makeGroup(existing: [TodoGroup], in context: ModelContext) -> TodoGroup` — 이름 `"새 그룹"`, `order` = 최대값 + 1 (없으면 0), 색 = `GroupColor.allCases` 중 기존 그룹이 안 쓰는 첫 색, 모두 쓰이면 `allCases[existing.count % 8]`. insert 후 돌려준다.
    - `static func rename(_ group: TodoGroup, to raw: String)` — 공백뿐이면 그대로 둔다, 아니면 앞뒤 공백을 뺀 이름으로.
    - `static func delete(_ group: TodoGroup, in context: ModelContext)` — 그룹만 삭제(할 일은 `.nullify`로 미분류).
  - `enum QuickDate: CaseIterable { case today, tomorrow }` + `var label: String` ("오늘","내일") + `func date(today: Date, calendar: Calendar) -> Date` (그날 0시)
  - `enum DayNormalizer { static func startOfDay(_ date: Date, calendar: Calendar) -> Date }` — 달력에서 고른 값을 저장하기 전에 항상 거친다.
  - `AppState` 추가·변경
    - `makeNewItem`: `.smart(.upcoming)` → `whenDate = 내일 0시`, `.smart(.logbook)` → `sidebar = .smart(.today)`로 바꾸고 `whenDate = today`. (`.unclassified`는 기본값 없음 유지.)
    - `func validateSidebar(groups: [TodoGroup], tags: [TodoTag])` — 선택이 `.group(id)`/`.tag(id)`인데 그 id가 목록에 없으면 `.smart(.today)`로. `.unclassified`는 그대로.
    - `func deleteGroup(_ group: TodoGroup, in context: ModelContext)` — 그 그룹이 선택 중이면 먼저 `.smart(.today)`로 바꾸고 `GroupEditing.delete` 후 save.

- [ ] **Step 1: 실패하는 테스트**

```swift
// GroupEditingTests
@Test func 새_그룹은_맨_뒤_순서와_안_쓰는_첫_색()      // 기존 lavender(order 0), blue(order 1) → 새 그룹 name "새 그룹", order 2, color .teal
@Test func 색을_다_쓰면_돌아가며_고른다()               // 8개 모두 사용 → allCases[8 % 8] == .lavender
@Test func 빈_이름으로_바꾸면_이전_이름_유지()
@Test func 그룹을_지워도_할일은_미분류로_남는다()
// QuickDateTests (today = day(2026,12,2, hour: 23))
#expect(QuickDate.today.date(today: t, calendar: testCalendar) == testCalendar.startOfDay(for: day(2026,12,2)))
#expect(QuickDate.tomorrow.date(today: t, calendar: testCalendar) == testCalendar.startOfDay(for: day(2026,12,3)))
#expect(DayNormalizer.startOfDay(day(2026,12,9, hour: 23), calendar: testCalendar) == testCalendar.startOfDay(for: day(2026,12,9)))
@Test func 밤_11시에_고른_마감도_D_day가_흔들리지_않는다() // deadline = DayNormalizer(12/4 23:30) → DueText(today: 12/2 09:00).detailDeadline == "12월 4일 (금) · D-2"
// AppStateTests
@Test func 다가오는_일에서_만든_할일은_When이_내일()      // rules.isUpcoming(item) == true
@Test func Logbook에서_만들면_오늘로_바뀐다()            // sidebar == .smart(.today), isInToday == true
@Test func 사라진_그룹_선택은_오늘로_돌아간다()           // sidebar = .group(id) → validateSidebar(groups: [], tags: []) → .smart(.today)
@Test func 사라진_태그_선택은_오늘로_돌아간다()
@Test func 선택_중인_그룹을_지우면_오늘로_돌아간다()       // deleteGroup → sidebar == .smart(.today), 할 일 group == nil
```

- [ ] **Step 2: 실패 확인** — 해당 세 스위트만
- [ ] **Step 3: 구현**
- [ ] **Step 4: 전체 테스트 통과 확인**
- [ ] **Step 5: 커밋** — `git commit -m "feat: 그룹·날짜 편집 규칙과 사이드바 선택 보완"`

---

### Task 4: 상세 패널 — 날짜·중요도·고정·그룹 편집

상세 패널의 "언제 할지 / 마감 / 중요도 / 상단 고정" 줄과 맨 위 그룹 표시를 편집 가능하게 바꾼다. 줄 모양(라벨 76폭, 아래 구분선)은 계획 1 그대로 둔다.

**Files:**
- Create: `ToDoDo/Features/Detail/DateFieldButton.swift`, `ToDoDo/Features/Detail/PriorityPicker.swift`, `ToDoDo/Features/Detail/GroupPickerButton.swift`
- Modify: `ToDoDo/Features/Detail/DetailView.swift` (`fields`, `titleBlock`의 그룹 표시, `pinIndicator` → 실제 토글)

**Interfaces:**
- Consumes: `QuickDate`, `DayNormalizer` (작업 3), `DueText`, `Priority`, `GroupColor.color`, `Theme`, `Metrics`, `Typography`
- Produces:
  - `struct DateFieldButton: View { let title: String; @Binding var date: Date?; let today: Date; let calendar: Calendar; let display: (Date) -> String }` — 값 글자(없으면 "없음", `Theme.subtle`)를 누르면 팝오버. 팝오버 안: 빠른 선택 버튼 "오늘"·"내일"(`QuickDate`), `DatePicker(.graphical)`, "지우기" 버튼(날짜가 있을 때만). 무엇을 고르든 `DayNormalizer`를 거쳐 저장하고 팝오버를 닫는다.
  - `struct PriorityPicker: View { @Binding var priority: Priority }` — 4단계를 가로로 나란히 둔 선택(선택된 항목 `Theme.sel` 바탕 + `Theme.accent` 글자, 나머지 `Theme.muted`). 각 항목에 `PriorityBars`(계획 1) 아이콘과 라벨.
  - `struct GroupPickerButton: View { @Binding var group: TodoGroup?; let groups: [TodoGroup] }` — 색 점 + 그룹명(없으면 "미분류")을 누르면 `Menu`: "미분류" + 그룹 목록(색 점 + 이름, `order` 순).
  - 고정 줄: 계획 1의 `pinIndicator` 모양을 버튼으로 만들어 누르면 `isPinned` 토글 (`Motion.standard`로 손잡이 이동).

- [ ] **Step 1: 뷰 구현.** "언제 할지"는 `display: appState.dueText.detailWhen`, "마감"은 `display: appState.dueText.detailDeadline`. 팝오버 바탕 `Theme.pop`, 테두리 `Theme.line`, 모서리 `Metrics.radiusCard`, 그림자는 팝오버에만. `DetailContent`는 `@Query(sort: \TodoGroup.order)`로 그룹 목록을 읽는다.
- [ ] **Step 2: 프리뷰** — 각 새 파일에 `#Preview`(다크). `DateFieldButton`은 팝오버 내용 뷰를 따로 프리뷰할 수 있게 `DateChoiceContent`로 분리해 렌더링한다. `RenderPreview`로 `DetailView` 다크·라이트를 렌더링해 줄 모양이 계획 1과 같고 시안과 어긋나지 않는지 확인.
- [ ] **Step 3: 앱 실행 확인 (가능하면)** — When을 내일로 바꾸면 할 일이 오늘에서 빠지고 다가오는 일에 나타나는지, 마감을 오늘로 바꾸면 줄 오른쪽에 굵은 "오늘 마감"이 보이는지, 그룹을 바꾸면 사이드바 개수가 바뀌는지.
- [ ] **Step 4: 전체 테스트** (회귀 없음)
- [ ] **Step 5: 커밋** — `git commit -m "feat: 상세 패널 날짜·중요도·고정·그룹 편집"`

---

### Task 5: 상세 패널 — 태그·하위 할 일 편집

**Files:**
- Create: `ToDoDo/Features/Detail/TagEditor.swift`, `ToDoDo/Features/Detail/SubtaskEditor.swift`
- Modify: `ToDoDo/Features/Detail/DetailView.swift` (`태그` 줄, `subtasks` 구역)

**Interfaces:**
- Consumes: `TagEditing`, `SubtaskEditing`, `Reorder` (작업 2), 작업 4의 `DetailView` 변경, 작업 6의 `RootView` 선택 정리 훅
- Produces:
  - `struct TagEditor: View { let item: TodoItem }` — 붙은 태그를 이름순 칩(`#이름`, 완전히 둥근 모양, `Theme.raise` 바탕, `Theme.line` 테두리, 마우스를 올리면 `xmark` 버튼)으로 보여 주고, 끝에 작은 입력 칸("태그 추가"). ↩ 또는 쉼표 입력 시 `TagEditing.addTag` 후 입력 칸 비움. 칩의 `xmark` → `TagEditing.removeTag`. (태그가 지워졌을 때 사이드바 선택 정리는 작업 6의 `RootView` 훅이 맡는다 — 이 작업은 작업 6 뒤에 실행한다.)
  - `struct SubtaskEditor: View { let item: TodoItem }` — 섹션 라벨 "하위 할 일 · 완료/전체"(하위가 없으면 "하위 할 일"). 각 줄: 체크 원(누르면 `isDone` 토글) · 제목(누르면 그 자리에서 편집, ↩/포커스 해제 시 `SubtaskEditing.rename`) · 마우스를 올리면 끌기 손잡이(`line.3.horizontal`). 맨 아래 "+ 하위 할 일 추가" 입력 칸: ↩ 시 `SubtaskEditing.add`하고 입력 칸에 포커스 유지(연달아 입력). 순서 변경은 줄을 `.draggable`로, 줄 사이를 `.dropDestination`으로 받아 `Reorder.move` 호출.
  - 하위 할 일이 하나도 없어도 구역(라벨 + 추가 칸)은 항상 보인다 (계획 1은 없으면 숨김).

- [ ] **Step 1: 뷰 구현.** 체크 원·글자 스타일은 계획 1의 하위 할 일 표시를 그대로 쓴다(완료: `Theme.accent` 원, 취소선, 투명도 0.6).
- [ ] **Step 2: 프리뷰** — `TagEditor`, `SubtaskEditor` 각각 `#Preview`(PreviewData), `DetailView` 다크·라이트 렌더링 확인.
- [ ] **Step 3: 앱 실행 확인 (가능하면)** — `#배포`/`배포`/`  배포` 입력 시 칩이 하나만 생기는지, 마지막 태그를 떼면 사이드바 태그 목록에서 사라지는지, 하위 할 일을 연달아 추가하고 끌어서 순서를 바꾼 뒤 앱을 다시 켜도 순서가 유지되는지.
- [ ] **Step 4: 전체 테스트**
- [ ] **Step 5: 커밋** — `git commit -m "feat: 상세 패널 태그·하위 할 일 편집"`

---

### Task 6: 사이드바 — 그룹 관리

시안 `E-dark-group-color.png`와 `E-Combined.html`의 "그룹 · 점을 눌러 색 변경", "+ 새 그룹"을 구현한다.

**Files:**
- Create: `ToDoDo/Features/Sidebar/GroupRow.swift`, `ToDoDo/Features/Sidebar/GroupColorPalette.swift`
- Modify: `ToDoDo/Features/Sidebar/SidebarView.swift`, `ToDoDo/Features/Shell/RootView.swift` (`groups`/`tags` 변화 시 `validateSidebar`)

**Interfaces:**
- Consumes: `GroupEditing`, `AppState.deleteGroup`, `AppState.validateSidebar` (작업 3), `Reorder` (작업 2), `GroupColor.color/label`
- Produces:
  - 섹션 라벨: "그룹 · 점을 눌러 색 변경"
  - `struct GroupRow: View` — 색 점(누르면 `GroupColorPalette` 팝오버) · 이름(더블클릭 또는 우클릭 메뉴 "이름 변경"으로 그 자리 편집, ↩/포커스 해제 시 `GroupEditing.rename`) · 미완료 개수. 우클릭 메뉴: "이름 변경", "그룹 삭제". 행 클릭은 계획 1처럼 그 그룹 선택.
  - `struct GroupColorPalette: View { @Binding var color: GroupColor }` — 8색 점을 한 줄(또는 4×2)로, 현재 색에 `Theme.accent` 테두리, 마우스를 올리면 색 이름(`label`) 툴팁. 고르면 닫힌다. 바꾼 색은 사이드바·목록·상세에 한꺼번에 반영된다(모델 값이라 자동).
  - "+ 새 그룹" (12, `Theme.subtle`): `GroupEditing.makeGroup` → 그 그룹을 사이드바에서 선택하고 이름 편집 상태로 연다.
  - 그룹 삭제: `confirmationDialog` — 제목 `"‘\(name)’ 그룹을 삭제할까요?"`, 메시지 `"할 일 \(n)개는 미분류로 옮겨집니다."`(n = 그 그룹의 미완료+완료 할 일 수, 0이면 메시지 생략), 버튼 "삭제"(destructive) / "취소". 확인 시 `appState.deleteGroup`.
  - 순서 변경: 그룹 행 `.draggable`, 행 사이 `.dropDestination` → `Reorder.move(groups, …)`.
  - `RootView`: `@Query`한 groups·tags의 개수가 바뀔 때 `appState.validateSidebar(groups:tags:)`.

- [ ] **Step 1: 뷰 구현.**
- [ ] **Step 2: 프리뷰** — `GroupColorPalette` `#Preview`, `SidebarView` 다크·라이트 렌더링을 시안(`E-dark.png` 사이드바, `E-dark-group-color.png`)과 비교.
- [ ] **Step 3: 앱 실행 확인 (가능하면)** — 새 그룹 → 이름 입력 → 색 변경이 목록 줄의 색 점에도 반영 / 그룹 끌어서 순서 변경 후 재실행해도 유지 / 선택 중인 그룹 삭제 → 오늘로 이동, 할 일은 미분류에 남음.
- [ ] **Step 4: 전체 테스트**
- [ ] **Step 5: 커밋** — `git commit -m "feat: 사이드바 그룹 추가·이름·색·순서·삭제"`

---

### Task 7: 마무리 확인

- [ ] **Step 1: 전체 테스트** — Expected: `** TEST SUCCEEDED **`, 경고 없음
- [ ] **Step 2: 프리뷰** — `RootView` 다크·라이트 렌더링, 계획 1과 비교해 배치가 깨지지 않았는지
- [ ] **Step 3: Leo와 앱 실행 확인** — 작업 4·5·6의 "앱 실행 확인" 항목 전체 + 계획 1 미확인 항목(⌘N 제목 입력, 완료→Logbook, ⌘1~4, ⌘⇧L, 종료 후 데이터 유지)
- [ ] **Step 4: 문제 없으면 커밋 정리 후 main 병합 여부를 Leo에게 묻는다**

**검증 기록 (2026-12-03, `93eb374`)** — 이전 비버전 SwiftData 구성으로 임시 저장소를 만들고 현재 V1에서 독립 프로세스로 두 번 다시 열었다. 제목, 메모, 마감, 그룹, 태그, 하위 할 일의 순서와 완료 상태를 모두 유지했다. 화면에서 편집과 포커스를 직접 확인하는 단계는 남아 있다.
