# 계획 4 — ⌘K 검색 · Quick Entry · 설정

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** ⌘K(⌘F)로 할 일·메모·하위 할 일·태그를 바로 찾고 목록·그룹으로 이동하며, 어떤 앱을 쓰든 ⌃⌥Space로 작은 창을 띄워 할 일을 넣고, 설정 창에서 Quick Entry 단축키와 외관을 바꾼다.

**Architecture:** 계획 1~3 구조를 따른다. 검색 매칭·순위·이동 목적지, Quick Entry 저장은 `Logic/`의 순수 함수로 두고 테스트한다. ⌘K 창은 메인 창 위에 겹쳐 그리는 SwiftUI 뷰(`RootView`의 overlay)이고, 열림 상태는 `AppState`가 갖는다. Quick Entry는 설계대로 AppKit `NSPanel`(앱을 앞으로 가져오지 않는 떠 있는 창)에 SwiftUI 뷰를 담고, 같은 `ModelContainer`의 `mainContext`에 저장한다. 그래서 메인 창의 `@Query`가 바로 갱신된다. 전역 단축키와 설정의 단축키 입력 칸은 KeyboardShortcuts 패키지가 맡는다. 설정은 SwiftUI `Settings` 장면(⌘,)이다.

**Tech Stack:** Swift 5 모드(기본 액터 MainActor), SwiftUI, SwiftData, AppKit(NSPanel, Features/QuickEntry 안에서만), Swift Testing, macOS 26.0+. 외부 의존성: [KeyboardShortcuts](https://github.com/sindresorhus/KeyboardShortcuts) 하나 (v1 유일).

**Spec:** `docs/superpowers/specs/2026-12-02-todo-app-design.md` ("입력과 조작", "검색", "화면 디자인"의 시스템 설정 따르기, "모션과 조작감" 표의 ⌘K 검색·Quick Entry 줄, "구현 방침"의 Quick Entry) · 토큰: `docs/design-tokens.md` · 시안: `docs/mockups/E-Combined.html` (사이드바 검색 칸, 안내 줄의 ⌃⌥Space) · 이전 계획: `docs/superpowers/plans/2026-12-03-plan3-keyboard-motion.md`

## 범위

- **포함**:
  - ⌘K·⌘F 검색 창: 제목·메모·하위 할 일·태그 검색(완료 포함), 자동 목록·그룹·미분류·태그로 이동. 사이드바 검색 칸을 누르면 같은 창이 열린다.
  - Quick Entry: 전역 ⌃⌥Space로 여닫는 떠 있는 창. 제목·메모·When·마감·중요도·그룹·태그를 넣고 ↩로 저장.
  - 설정 창(⌘,): Quick Entry 단축키 바꾸기, 외관(시스템/라이트/다크).
  - 모션: ⌘K 창이 살짝 튀어나오듯 등장, 결과 재정렬; Quick Entry 창이 펼쳐지듯 등장. 둘 다 동작 줄이기면 페이드만.
- **제외 (계획 5)**: 마감 알림과 설정의 알림 시각, 1,000개 성능 점검, .dmg. (설정의 알림 시각 항목은 계획 5가 이 설정 화면에 더한다.)
- **v1에서 하지 않음 (설계 그대로)**: ⌘K에서 할 일을 조작하는 명령(완료·삭제 등).

## 실행 순서

- 브랜치: main에서 `feat/plan4-search-quickentry`.
- **작업 0 (Leo가 직접, 작업 4 전에)**: KeyboardShortcuts 패키지 추가. 프로젝트 파일은 손대지 않는 규칙이라 Xcode 화면에서 한다.
  1. Xcode → File → Add Package Dependencies…
  2. 주소 `https://github.com/sindresorhus/KeyboardShortcuts`, Dependency Rule은 "Up to Next Major Version"(제안되는 최신 버전 그대로).
  3. Add to Target: `ToDoDo` (테스트 대상에는 넣지 않는다).
  4. 컨트롤러가 빌드로 `import KeyboardShortcuts`가 되는지 확인하고 main에 커밋한다 (`chore: KeyboardShortcuts 패키지 추가`).
- 병렬 실행 순서:
  1. **작업 1 ‖ 2**: 1은 검색 규칙(Logic), 2는 Quick Entry 저장 규칙(Logic)과 `TagEditor`의 태그 나누기 이동. 파일이 겹치지 않는다.
  2. **작업 3 ‖ 4**: 3은 Search 폴더·RootView·SidebarView·`ShellCommands`, 4는 QuickEntry 폴더·`ToDoDoApp` 구조체. `ToDoDoApp.swift`를 둘 다 만지지만 3은 `ShellCommands`만, 4는 `ToDoDoApp` 구조체만 바꾼다. 4는 작업 0이 끝나야 시작한다.
  3. **작업 5**: 설정 창 (4의 단축키 이름을 쓴다).
  4. **작업 6**: 마무리.

## Leo 확인 필요 (기본값으로 진행, 바꾸려면 실행 전에 알려 주기)

1. **Quick Entry 기본값**: 아무것도 고르지 않고 저장하면 When·마감 없이 미분류에 들어간다. 오늘 목록에 넣으려면 창에서 When "오늘"을 누른다. (대안: When 기본값을 오늘로.)
2. **Quick Entry 저장과 닫기**: ↩로 저장하면 창이 닫히고, 쓰던 앱이 그대로 앞에 있다(ToDoDo 창이 튀어나오지 않음). 제목이 비면 ↩는 아무 일도 하지 않는다. Esc나 창 바깥 클릭은 저장 없이 닫는다. 단축키를 다시 누르면 닫힌다. 메모 칸 줄바꿈은 ⌥↩다.
3. **검색 결과 열기**: 할 일을 고르면 그 할 일이 보이는 목록으로 옮겨 선택한다. 완료한 할 일은 Logbook, 미완료는 소속 그룹, 그룹이 없으면 미분류.
4. **빈 검색 창**: ⌘K를 막 열었을 때(입력 없음)는 자동 목록 4개와 그룹 전체를 보여 줘서 키보드로 목록을 옮기는 데 쓴다.
5. **설정 항목**: Quick Entry 단축키와 외관(시스템/라이트/다크) 두 개만. 알림 시각은 계획 5에서 더한다.

## Global Constraints

- 최소 macOS 26.0. `.xcodeproj`는 직접 수정하지 않는다. 폴더 동기화라 파일만 만들면 된다. 패키지 추가는 작업 0(Leo)뿐이다.
- SwiftData 모델 속성을 바꾸지 않는다. 바꿔야 하면 멈추고 묻는다.
- 색·글자·간격은 `docs/design-tokens.md` 값만 쓴다.
  - 강조색은 라벤더 `#5E6AD2`(`Theme.accent`) 하나뿐이다. 그 외의 색은 그룹 색뿐이다.
  - ⌘K 창과 Quick Entry 창은 팝오버로 보고 `Theme.pop` 바탕, `Theme.line` 테두리, 카드 모서리 `Metrics` 12, 팝오버 그림자 `.shadow(color: .black.opacity(0.25), radius: 12, y: 8)`를 쓴다.
  - 단축키 글자는 `Typography.mono`.
- 모션: `Motion.standard(reduceMotion:)`만 쓴다. 등장 모션은 `.scale(0.98)` + `.opacity` 전환이고, 동작 줄이기면 `.opacity`만. 애니메이션 중에도 입력을 막지 않는다. 튀는 효과 금지.
- 키 처리:
  - 검색 칸에 커서가 있는 동안 ↑↓는 결과 선택, ↩는 연다, Esc는 닫는다. 목록의 Space·⌘⌫ 등은 검색 창이 열려 있으면 동작하지 않는다(목록 포커스가 없으므로).
  - 검색 창을 닫으면 `appState.requestListFocus()`로 목록이 키를 받게 한다.
- 저장: 새로 만든 객체는 `persistentModelID`를 쓰기 전에 저장한다. 날짜는 그날 0시로 저장한다(`DayNormalizer.startOfDay`).
- 코드 규칙: `Models/`와 `Logic/`은 AppKit을 import하지 않는다(KeyboardShortcuts도). 설계 문서에 없는 기능은 추가하지 않는다. 낯선 Swift/SwiftUI/AppKit 패턴에는 짧은 한국어 주석. 커밋 메시지는 한국어.
- 테스트: 스위트는 `@MainActor`. 컨테이너는 지역 변수로 붙잡는다(`let container = try AppSchema.makeContainer(inMemory: true); let context = container.mainContext`). 날짜는 `ToDoDoTests/TestDates.swift`의 `testCalendar`와 `day(_:_:_:hour:)`.
- 테스트 명령: `xcodebuild -scheme ToDoDo -destination 'platform=macOS' -derivedDataPath build/DerivedData test -only-testing:ToDoDoTests 2>&1 | tail -20`
- 화면을 바꾸면 프리뷰를 남긴다. 작업 트리에서 일하는 구현자는 프리뷰를 남기기만 하고, `RenderPreview` 렌더링은 컨트롤러가 합친 뒤에 한다.

## Review Focus

1. **한글 입력 중 ↩**: 검색 칸이나 Quick Entry 제목에 한글을 치다 바로 ↩를 누르면 마지막 음절까지 들어간 값으로 열기·저장해야 한다. 저장 후 칸 비우기는 `TagEditor.commit()`처럼 값을 먼저 읽고 다음 차례로 미룬다. → 작업 3·4 구현 규칙 + 작업 6 수동 확인.
2. **검색이 너무 엄격하거나 느슨함**: 대소문자 무시, 여러 단어는 모두 들어 있어야 함(각 단어가 다른 칸에 있어도 됨), `#배포`는 태그 "배포"와 맞음, 공백만 입력은 결과 없음. → 작업 1 테스트.
3. **검색 결과를 열었는데 안 보임**: 완료한 할 일은 Logbook, 그룹 있는 미완료는 그 그룹, 없으면 미분류로 가서 선택돼야 한다. → 작업 1(`destination(for:)`) + 작업 3(`AppState.openSearchResult`) 테스트.
4. **Quick Entry를 열어 둔 사이 데이터가 바뀜**: 고른 그룹이 그 사이 지워졌으면 미분류로 저장한다. 태그 "Deploy, deploy, 배포"는 태그 두 개다(기존 "DEPLOY"가 있으면 그것을 재사용). → 작업 2 테스트.
5. **Quick Entry가 다른 앱을 밀어냄**: 다른 앱(Safari 등)을 쓰다 ⌃⌥Space → 입력 → ↩ 하면 Safari가 계속 앞에 있고 ToDoDo 메인 창은 앞으로 나오지 않아야 한다. 전체 화면 앱 위에서도 열린다. → 작업 4 구현 규칙 + 작업 6 수동 확인.

---

### Task 1: 검색 규칙

**Files:**
- Create: `ToDoDo/Logic/SearchMatcher.swift`
- Test: `ToDoDoTests/SearchMatcherTests.swift`

**Interfaces:**
- Consumes: `TodoItem`(title, notes, subtasks, tags, completedAt, createdAt, group), `TodoGroup.name`, `TodoTag.name`, `SmartList.allCases`, `SidebarSelection`
- Produces: `enum SearchMatcher`
  - `static func tokens(_ query: String) -> [String]`: 공백·줄바꿈으로 나누고, 각 조각의 앞쪽 `#`을 걷고(`TagEditing.normalizedName`), 빈 조각은 버린다.
  - `static func matches(_ item: TodoItem, tokens: [String]) -> Bool`: 모든 토큰이 제목·메모·하위 할 일 제목·태그 이름 중 어딘가에 들어 있으면 true. 비교는 `localizedStandardContains`(대소문자·전각/반각 무시). 토큰이 비면 false.
  - `static func items(matching query: String, in items: [TodoItem], limit: Int = 50) -> [TodoItem]`: 맞는 할 일을 순위대로, 최대 `limit`개. 순위: ① 모든 토큰이 제목에 있는 것 먼저 ② 미완료 먼저 ③ 미완료는 `createdAt` 최신순, 완료는 `completedAt` 최신순.
  - `static func destinations(matching query: String, groups: [TodoGroup], tags: [TodoTag], hasUnclassified: Bool) -> [SidebarSelection]`: 앞뒤 공백을 걷은 입력이 비면 `SmartList.allCases`(순서대로) + 그룹 전체(받은 순서). 아니면 이름에 입력이 들어간 자동 목록 → 그룹 → 미분류("미분류", `hasUnclassified`일 때만) → 태그 순. 태그는 `#`을 걷고 비교한다.
  - `static func destination(for item: TodoItem) -> SidebarSelection`: 완료면 `.smart(.logbook)`, 그룹이 있으면 `.group(그룹 ID)`, 아니면 `.unclassified`.

- [ ] **Step 1: 실패하는 테스트**

```swift
@Test func 토큰은_공백으로_나누고_샵을_걷는다()   // tokens("  #배포  고객사A ") == ["배포", "고객사A"]; tokens("   ") == []
@Test func 대소문자_무시()                         // 제목 "Deploy patch" ↔ "deploy" → true
@Test func 여러_단어는_모두_맞아야_하고_칸이_달라도_된다()  // 제목 "운영 패치", 메모 "고객사A 서버" → "패치 고객사A" true, "패치 고객사B" false
@Test func 하위할일과_태그도_찾는다()              // 하위 "로그 확인" → "로그" true; 태그 "배포" → "#배포" true
@Test func 완료한_할일도_결과에_있다()             // completedAt 있는 항목이 items(matching:)에 포함
@Test func 순위는_제목맞음_미완료_최신순()
// a: 제목에 "패치"·미완료·createdAt 12/1, b: 메모에만 "패치"·미완료·12/2,
// c: 제목에 "패치"·완료(completedAt 12/2), d: 제목에 "패치"·미완료·12/2
// → items(matching: "패치") == [d, a, c, b]
@Test func 결과는_limit까지()                      // 60개 → limit 50이면 50개
@Test func 빈_입력은_결과_없음()                   // items(matching: " ") == []
@Test func 빈_입력의_목적지는_자동목록과_그룹()     // destinations("", [g1,g2], …) == [.smart(.today), .smart(.upcoming), .smart(.pinned), .smart(.logbook), .group(g1), .group(g2)]
@Test func 목적지는_이름으로_거른다()               // 그룹 "고객사A 유지보수", 태그 "고객"; "고객" → [.group(g), .tag(t)]; "미분" + hasUnclassified false → []
@Test func 결과를_열_목적지()                       // 완료 → .smart(.logbook); 그룹 g 미완료 → .group(g.id); 그룹 없음 → .unclassified
```

- [ ] **Step 2: 실행해 실패 확인** (`cannot find 'SearchMatcher' in scope`)
- [ ] **Step 3: 구현** `ToDoDo/Logic/SearchMatcher.swift`. AppKit·SwiftUI import 없이 Foundation·SwiftData만.
- [ ] **Step 4: 전체 테스트 통과 확인**
- [ ] **Step 5: 커밋** `feat: 검색 매칭·순위·이동 목적지 규칙`

### Task 2: Quick Entry 저장 규칙

**Files:**
- Create: `ToDoDo/Logic/QuickEntryDraft.swift`
- Modify: `ToDoDo/Logic/TagEditing.swift` (태그 나누기 함수 이동), `ToDoDo/Features/Detail/TagEditor.swift` (옮긴 함수 호출로 바꾸기, 동작 같음)
- Test: `ToDoDoTests/QuickEntryDraftTests.swift`, `ToDoDoTests/TagEditingTests.swift`에 1개 추가

**Interfaces:**
- Consumes: `TagEditing.addTag(named:to:existing:in:)`, `DayNormalizer.startOfDay`, `Priority`
- Produces:
  - `TagEditing.addTags(from input: String, to item: TodoItem, in context: ModelContext)`: 지금 `TagEditor.addTags`를 그대로 옮긴다(쉼표로 나누고, 저장소의 기존 태그와 이번에 만든 태그를 재사용). `TagEditor`는 이것을 부른다.
  - `struct QuickEntryDraft: Equatable`
    - `var title = ""`, `var notes = ""`, `var whenDate: Date?`, `var deadline: Date?`, `var priority: Priority = .none`, `var groupID: PersistentIdentifier?`, `var tagText = ""`(쉼표로 구분한 태그 입력 그대로)
    - `var canSave: Bool`: 제목이 공백뿐이 아니면 true.
    - `func save(groups: [TodoGroup], calendar: Calendar, in context: ModelContext) -> TodoItem?`: `canSave`가 false면 nil. 아니면 `TodoItem`을 만들어 넣고 값을 옮긴 뒤 저장(`try context.save()`, 실패 시 `assertionFailure`)하고 돌려준다. 제목·메모는 앞뒤 공백을 걷는다. 날짜는 그날 0시. `groupID`가 `groups`에 없으면 그룹 없음(미분류). 태그는 `TagEditing.addTags(from: tagText, …)`. `createdAt`은 기본값(지금).

- [ ] **Step 1: 실패하는 테스트**

```swift
// TagEditingTests
@Test func 쉼표로_나눈_태그를_기존_태그와_합친다()  // 기존 "DEPLOY"; addTags("deploy, 배포, 배포, ") → 할 일 태그 이름 집합 == {"DEPLOY","배포"}, 저장소 태그 총 2개
// QuickEntryDraftTests
@Test func 제목이_비면_저장하지_않는다()           // title "  " → canSave false, save(...) == nil, 저장소 TodoItem 0개
@Test func 모든_값을_옮겨_저장한다()
// title " 패치 배포 ", notes "서버 A", whenDate day(2026,12,3,hour:15), deadline day(2026,12,5,hour:9), priority .high, groupID g, tagText "배포"
// → title "패치 배포", notes "서버 A", whenDate == day(2026,12,3), deadline == day(2026,12,5), priority .high, group === g, 태그 이름 ["배포"], completedAt nil
@Test func 지워진_그룹이면_미분류()                // groupID = 지운 그룹의 ID, groups에 없음 → item.group == nil
@Test func 아무것도_고르지_않으면_날짜와_그룹_없음() // title만 → whenDate nil, deadline nil, group nil, priority .none
```

- [ ] **Step 2: 실행해 실패 확인**
- [ ] **Step 3: 구현** `addTags` 이동 → `QuickEntryDraft`.
- [ ] **Step 4: 전체 테스트 통과 확인** (기존 `TagEditorTests` 포함)
- [ ] **Step 5: 커밋** `feat: Quick Entry 저장 규칙과 태그 나누기 공용화`

### Task 3: ⌘K 검색 창

**Files:**
- Create: `ToDoDo/Features/Search/SearchPalette.swift`
- Modify:
  - `ToDoDo/Features/Shell/AppState.swift` (검색 창 상태와 결과 열기)
  - `ToDoDo/Features/Shell/RootView.swift` (overlay, `ShellActions.openSearch`)
  - `ToDoDo/ToDoDoApp.swift` (`ShellCommands`만: "찾기" ⌘K·⌘F)
  - `ToDoDo/Features/Sidebar/SidebarView.swift` (`searchField`를 누르면 검색 창 열기)
- Test: `ToDoDoTests/AppStateTests.swift`에 추가

**Interfaces:**
- Consumes: 작업 1의 `SearchMatcher.items(matching:in:limit:)`, `destinations(matching:groups:tags:hasUnclassified:)`, `destination(for:)`; `appState.rules.count(in: nil, from:)`(미분류 유무); `Motion.standard`
- Produces:
  - `AppState.isSearchPresented: Bool` (기본 false)
  - `AppState.openSearchResult(_ destination: SidebarSelection, itemID: PersistentIdentifier?)`: `sidebar = destination`, `selectedItemID = itemID`(nil이면 그대로가 아니라 nil로 비움), `isSearchPresented = false`, `requestListFocus()`.
  - `ShellActions.openSearch: () -> Void`

**화면 규칙:**
- **배치**: `RootView`의 `NavigationSplitView` 위 overlay. 창 위쪽 가운데, 위 여백 `Metrics.s32`·너비 560. 바깥은 투명한 클릭 영역이고, 누르면 닫는다(어둡게 덮지 않는다).
- **구성**: 맨 위 검색 칸(돋보기 아이콘, 자리표시 "검색", 오른쪽에 `esc` 글자 `Typography.mono`) → 구분선 → 결과 목록(최대 높이 400, 스크롤). 결과는 "이동" 묶음(목적지) 다음 "할 일" 묶음. 묶음 제목은 사이드바 섹션 라벨 모양.
  - 목적지 줄: 자동 목록은 `SmartList.symbol`과 이름, 그룹은 그룹 색 점과 이름, 미분류는 `Theme.off` 점, 태그는 `#이름`.
  - 할 일 줄: 제목(`displayTitle`), 둘째 줄에 그룹 이름(없으면 "미분류")과, 완료한 할 일이면 "완료"를 `Theme.subtle`로.
  - 하이라이트 줄은 `Theme.raise` 바탕 + `Theme.focusRing` 테두리(목록 선택 줄과 같은 모양).
- **키**: 열리면 검색 칸에 포커스. ↑↓(`.onKeyPress`)로 하이라이트 이동(끝에서 멈춤), ↩(`.onSubmit`)로 열기, Esc(`.onExitCommand`)로 닫기. 입력이 바뀌면 하이라이트는 첫 줄로. 줄을 클릭해도 연다.
- **열기**: 목적지는 `openSearchResult(dest, itemID: nil)`, 할 일은 `openSearchResult(SearchMatcher.destination(for: item), itemID: item.persistentModelID)`. 닫을 때 입력은 비운다(다음에 열면 빈 창).
- **데이터**: `@Query`로 할 일·그룹(order 순)·태그(이름순)를 읽어 `SearchMatcher`에 넘긴다. 입력이 바뀔 때만 다시 계산한다.
- **모션**: 창 등장·사라짐은 Global Constraints의 전환. 결과 목록 변화는 `.animation(Motion.standard(reduceMotion:), value: 결과 ID 배열)`.
- **메뉴**: `ShellCommands`에 "찾기" 버튼 두 개(⌘K, ⌘F), 보기 메뉴의 목록 항목들 앞에 넣는다. 둘 다 `actions?.openSearch()`. 기본 편집 메뉴의 ⌘F(찾기)와 겹치면 메뉴에서 어느 쪽이 실행되는지 앱에서 확인하고, 겹치면 `CommandGroup(replacing: .textEditing)`은 쓰지 말고 보고서에 적는다(입력창의 기본 편집 명령을 지우지 않기 위해).
- **사이드바**: `searchField`를 `Button`으로 감싸 `appState.isSearchPresented = true`. 모양은 그대로.

- [ ] **Step 1: 실패하는 테스트** (`AppStateTests`)

```swift
@Test func 검색_결과를_열면_목록을_옮기고_선택하고_닫는다()
// state.isSearchPresented = true; let before = state.listFocusRequest
// openSearchResult(.smart(.logbook), itemID: id) → sidebar == .smart(.logbook), selectedItemID == id, isSearchPresented == false, listFocusRequest != before
@Test func 목적지만_열면_선택을_비운다()            // selectedItemID = id 상태에서 openSearchResult(.group(g), itemID: nil) → selectedItemID == nil
```

- [ ] **Step 2: 실행해 실패 확인**
- [ ] **Step 3: `AppState` 구현, 테스트 통과 확인**
- [ ] **Step 4: `SearchPalette`(프리뷰: `PreviewData` 컨테이너로 빈 입력·"패치" 입력, 다크·라이트), `RootView` overlay와 메뉴, 사이드바 검색 칸**
- [ ] **Step 5: 빌드·전체 테스트 통과, 렌더할 프리뷰 목록과 ⌘F 충돌 확인 결과를 보고서에 적기**
- [ ] **Step 6: 커밋** `feat: ⌘K 검색 창`

### Task 4: Quick Entry 창과 전역 단축키

작업 0(패키지 추가)이 끝난 뒤 시작한다.

**Files:**
- Create:
  - `ToDoDo/Features/QuickEntry/QuickEntryShortcut.swift`
  - `ToDoDo/Features/QuickEntry/QuickEntryPanel.swift`
  - `ToDoDo/Features/QuickEntry/QuickEntryView.swift`
- Modify: `ToDoDo/ToDoDoApp.swift` (`ToDoDoApp` 구조체만)

**Interfaces:**
- Consumes: 작업 2의 `QuickEntryDraft`(`canSave`, `save(groups:calendar:in:)`); 상세 패널의 `DateFieldButton(title:date:today:calendar:display:)`, `PriorityPicker(priority:)`, `GroupPickerButton(group:groups:isPresented:onDone:)`; `DueText.detailWhen`(날짜 표시); `QuickDate`
- Produces:
  - `extension KeyboardShortcuts.Name { static let quickEntry = Self("quickEntry", default: .init(.space, modifiers: [.control, .option])) }`
  - `final class QuickEntryPanelController`: `init(container: ModelContainer)`, `func toggle()`, `func close()`.

**구현 규칙:**
- **패널**: `NSPanel` 하위 클래스에서 `canBecomeKey`를 true로 둔다(글자 입력 가능). styleMask `[.nonactivatingPanel, .titled, .fullSizeContentView]`, 제목 막대 숨김·투명, `level = .floating`, `collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]`, `hidesOnDeactivate = false`, `isMovableByWindowBackground = true`, 바탕 투명(모양은 SwiftUI 뷰가 그림).
  - **열기**: 매번 새 `NSHostingView(rootView: QuickEntryView(...).modelContainer(container))`를 넣어 빈 입력으로 시작한다. 마우스가 있는 화면의 가로 가운데, 위에서 1/4 지점에 놓는다. `makeKeyAndOrderFront`. `NSApp.activate`를 부르지 않는다(쓰던 앱이 앞에 남도록).
  - **닫기**: 저장, Esc, 단축키 다시 누름, 패널이 key를 잃음(`NSWindow.didResignKeyNotification`, 바깥 클릭) 때 닫는다. 단, 패널 안의 팝오버(날짜·그룹)가 열려 key를 가져간 경우는 닫지 않는다. 팝오버 창의 `parent`가 이 패널인지로 구분한다.
- **ToDoDoApp**: `container`를 `init()`에서 만들고, 같은 `init()`에서 `QuickEntryPanelController(container:)`를 만들어 속성에 담고 `KeyboardShortcuts.onKeyUp(for: .quickEntry) { controller.toggle() }`를 등록한다.
- **QuickEntryView**: `onClose: () -> Void`를 받는다. 너비 520, `Theme.pop` 바탕 카드(Global Constraints 모양), 안쪽 여백 `Metrics.s16`.
  - 1줄: 제목 `TextField("새 할 일")`, 상세 제목 글자 모양. 열리면 포커스.
  - 2줄: 메모 `TextField("메모", axis: .vertical)`, `lineLimit(1...4)`. ↩는 저장, ⌥↩는 줄바꿈.
  - 3줄: `DateFieldButton` "언제"·"마감", `PriorityPicker`, 그룹(`GroupPickerButton`, `draft.groupID` ↔ `TodoGroup?`로 잇는 Binding), 태그 `TextField("태그, 쉼표로 구분")`.
  - 맨 아래 안내: `↩ 저장 · esc 닫기` (`Typography.mono` + `Theme.subtle`).
  - **↩**: 어느 칸에서든 `.onSubmit` → `canSave`일 때만 `draft.save(...)` 후 `onClose()`. 값은 한글 조합이 끝난 뒤 읽히도록, 저장을 `Task { @MainActor in ... }`로 한 차례 미룬다(Review Focus 1).
  - **Esc**: `.onExitCommand` → `onClose()`. 팝오버가 열려 있을 때의 Esc는 팝오버만 닫는다(계획 3 동작 그대로).
  - **모션**: 처음 나타날 때 Global Constraints의 등장 전환(`@State` 플래그를 `onAppear`에서 켜는 방식).
  - `today`와 `calendar`는 `Date()`·`.current`로 연 순간 값을 쓴다.
- **프리뷰**: `QuickEntryView` 다크·라이트(`PreviewData` 컨테이너, `onClose: {}`).

- [ ] **Step 1:** `QuickEntryShortcut`과 `QuickEntryView`(프리뷰 포함). 빌드 통과.
- [ ] **Step 2:** `QuickEntryPanelController`와 `ToDoDoApp` 연결. 빌드 통과.
- [ ] **Step 3:** 앱을 실행해 다른 앱 위에서 ⌃⌥Space → 입력 → ↩, Esc, 바깥 클릭, 팝오버 열고 고르기를 확인할 수 있으면 확인하고, 못 한 항목은 보고서에 적는다.
- [ ] **Step 4:** 전체 테스트 통과, 렌더할 프리뷰 목록을 보고서에 적기.
- [ ] **Step 5: 커밋** `feat: Quick Entry 창과 전역 단축키`

### Task 5: 설정 창

**Files:**
- Create: `ToDoDo/Features/Settings/SettingsView.swift`
- Modify: `ToDoDo/ToDoDoApp.swift` (`Settings` 장면 추가), `ToDoDo/Design/AppearanceMode.swift` (`title`)
- Test: `ToDoDoTests/AppearanceModeTests.swift`에 1개 추가

**Interfaces:**
- Consumes: 작업 4의 `KeyboardShortcuts.Name.quickEntry`, `KeyboardShortcuts.Recorder`
- Produces: `AppearanceMode.title: String` ("시스템 설정 따르기" / "라이트" / "다크")

**화면 규칙:**
- `Settings { SettingsView() }`. 메뉴의 "설정…"(⌘,)은 시스템이 만든다.
- `Form`(`.formStyle(.grouped)`), 너비 440:
  - "Quick Entry" 줄: `KeyboardShortcuts.Recorder("단축키", name: .quickEntry)`. 아래 설명 "어떤 앱을 쓰고 있든 이 키로 할 일 입력 창을 엽니다."
  - "외관" 줄: `Picker`(`.segmented` 아님, 기본 팝업)로 `AppearanceMode.allCases`, `@AppStorage("appearance")`에 묶는다.
- 설정 창도 `.preferredColorScheme(appearance.colorScheme)`를 따른다.

- [ ] **Step 1: 실패하는 테스트** `@Test func 외관_이름()` — `AppearanceMode.allCases.map(\.title) == ["시스템 설정 따르기", "라이트", "다크"]`
- [ ] **Step 2: 실행해 실패 확인**
- [ ] **Step 3: 구현** (`title`, `SettingsView` 다크·라이트 프리뷰, `Settings` 장면)
- [ ] **Step 4: 빌드·전체 테스트 통과, 프리뷰 목록을 보고서에 적기**
- [ ] **Step 5: 커밋** `feat: 설정 창(Quick Entry 단축키·외관)`

### Task 6: 마무리

**Files:**
- Modify: `ToDoDo/Features/TaskList/ShortcutHintBar.swift`, 필요하면 앞 작업 파일

- [ ] **Step 1:** 안내 줄에 `⌘K 검색`과 Quick Entry 키를 넣는다. Quick Entry 키는 고정 글자가 아니라 `KeyboardShortcuts.getShortcut(for: .quickEntry)?.description`이고, 꺼져 있으면 항목을 뺀다. 순서는 시안(Space 완료 → ⌘T → ⌘D → ⌘P → Quick Entry → ⌘⇧L) 뒤에 ⌘K.
- [ ] **Step 2:** 컨트롤러가 프리뷰를 렌더링한다: `RootView`(검색 창 닫힘 다크·라이트), `SearchPalette`, `QuickEntryView`, `SettingsView`, `ShortcutHintBar`.
- [ ] **Step 3: 앱에서 직접 확인** (실제 데이터로, 바꾼 데이터는 되돌린다)
  - ⌘K·⌘F·사이드바 검색 칸이 같은 창을 연다. 빈 창에서 ↓↓↩로 목록 이동.
  - 한글로 제목 일부·메모 단어·하위 할 일 단어·`#태그`를 검색 → 결과 열기 → 그 목록에서 선택됨, 바로 ↓·Space가 목록에 먹음.
  - 완료한 할 일 검색 → Logbook에서 선택됨.
  - Safari 등 다른 앱 앞에서 ⌃⌥Space → 한글 제목 → 바로 ↩ → 마지막 음절까지 저장, Safari가 앞에 남음, ToDoDo의 목록 개수가 바로 바뀜.
  - Quick Entry: Esc·바깥 클릭·단축키 재입력으로 닫힘, 날짜·그룹 팝오버를 열고 고를 때 창이 닫히지 않음.
  - 설정에서 단축키를 바꾸면 새 키로 열린다(안내 줄은 다음에 다시 그려질 때 반영돼도 된다). 외관을 "시스템 설정 따르기"로 두면 시스템을 따른다.
  - 동작 줄이기를 켜면 두 창이 페이드로만 나타남.
- [ ] **Step 4:** 전체 테스트 통과 확인
- [ ] **Step 5: 커밋** `chore: 계획 4 마무리 — 안내 줄과 확인`

**입력 검증 (2026-12-03, `93eb374`)** — 격리된 Debug 앱에 별도 단축키를 지정해 Quick Entry를 열고, 한글 제목을 입력한 뒤 Return을 눌렀다. 창이 닫히고 샘플 저장소에 제목이 한 건 저장됐다. Quick Entry를 열기 전에 두벌식으로 전환한 뒤 물리 키 위치에 해당하는 이벤트로 `한글`을 조합해 Return 한 번으로 저장되는 것도 확인했다. 다른 앱이 앞에 있는 상황과 기본 단축키 `⌃⌥Space`는 이번 검증에 포함되지 않았다.
