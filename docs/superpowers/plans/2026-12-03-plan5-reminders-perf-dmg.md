# 계획 5 — 마감 알림 · 성능 점검 · .dmg 배포

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 마감일 아침(기본 오전 9시, 설정에서 변경)에 macOS 알림으로 알리고, 할 일 1,000개에서도 목록 전환·검색이 즉시인지 확인하며, 다른 Mac에 설치할 .dmg를 스크립트 하나로 만든다. 이것으로 v1 기능 범위가 끝난다.

**Architecture:** 계획 1~4 구조를 따른다. "어느 날 몇 시에 무슨 문구로 알릴지"는 `Logic/DeadlineReminders`의 순수 함수로 두고 테스트한다. 실제 예약은 `Features/Notifications/DeadlineNotifier`가 맡는다. 이 객체는 `ToDoDoApp`이 만들고, 앱 시작·저장(`ModelContext.didSave`)·알림 시각 변경 때마다 우리 알림을 전부 지우고 다시 예약한다(차이 계산 없이 통째로 다시 예약, 0.5초 모아 처리). 메인 창과 Quick Entry가 같은 `mainContext`에 저장하므로 둘 다 자동으로 반영된다. 성능 점검은 DEBUG 빌드에서만 켜지는 별도 샘플 저장소(1,000개)로 한다. 실제 데이터는 건드리지 않는다. .dmg는 `scripts/make-dmg.sh`가 archive → .app 복사 → `hdiutil` 순서로 만든다.

**Tech Stack:** Swift 5 모드(기본 액터 MainActor), SwiftUI, SwiftData, UserNotifications(Features/Notifications·Settings 안에서만), Swift Testing, macOS 26.0+, bash + `xcodebuild` + `hdiutil`. 새 외부 의존성 없음.

**Spec:** `docs/superpowers/specs/2026-12-02-todo-app-design.md` ("알림", "구현 방침"의 알림·성능 목표, "테스트 범위"의 알림 시각 계산·1,000개 샘플, "배포 (다른 Mac에 설치)") · 토큰: `docs/design-tokens.md` · 이전 계획: `docs/superpowers/plans/2026-12-03-plan4-search-quickentry-settings.md`

## 범위

- **포함**:
  - 마감 알림: 미완료 할 일의 마감일, 설정한 시각에 macOS 알림. 같은 날 마감은 알림 하나로 묶는다.
  - 설정 창에 "알림" 구역: 알림 시각(시:분), 권한이 꺼져 있으면 안내와 "시스템 설정 열기" 버튼.
  - 성능 점검: DEBUG 전용 샘플 저장소(1,000개), 규칙 함수 속도 가드 테스트, 앱에서 실행·목록 전환·검색 체감 확인. 목표를 못 맞추면 원인을 찾아 고친다.
  - 배포: `scripts/make-dmg.sh` 하나로 `dist/ToDoDo-<버전>.dmg` 생성.
- **v1에서 하지 않음 (설계 그대로)**: When 날짜 알림, 시간 단위 마감, Developer ID 서명·공증.
- **제외 (따로 필요할 때)**: 계획 4 검토에서 남긴 사소한 개선 중 성능과 무관한 것(Quick Entry 창이 위로 자라는 방향, 화면 위 여백 24pt, 프리뷰 색 구성표·중복 문자열 정리, ⌘K 재입력 시 포커스·스크롤 위치). 실제로 써 보고 거슬리면 Leo가 말한다.

## 실행 순서

- 브랜치: main에서 `feat/plan5-reminders-perf-dmg`.
- 병렬 실행 순서:
  1. **작업 1 ‖ 5**: 1은 알림 규칙(Logic, 테스트), 5는 .dmg 스크립트(`scripts/`, `.gitignore`). 파일이 겹치지 않는다.
  2. **작업 2 ‖ 3**: 2는 `Features/Notifications/`와 `ToDoDoApp` 구조체, 3은 `SettingsView`. 둘 다 작업 1의 이름을 쓴다.
  3. **작업 4**: 성능 점검 (`ToDoDoApp.swift`를 2 다음에 고친다).
  4. **작업 6**: 마무리.

## Leo 확인 필요 (기본값으로 진행, 바꾸려면 실행 전에 알려 주기)

1. **같은 날 마감 묶기**: 같은 날 마감인 할 일이 여러 개면 알림 하나로 보낸다. 제목 "오늘 마감", 본문 "A, B 외 3개". (대안: 할 일마다 알림 하나씩.)
2. **지난 시각은 알리지 않음**: 오늘 마감인데 알림 시각이 이미 지났으면(예: 10시에 앱을 처음 켬) 뒤늦게 알리지 않는다. 오늘 목록이 그 역할을 한다.
3. **권한 요청 시점**: 앱을 처음 켤 때 macOS 알림 권한을 묻는다. 거부하면 설정 창에 "알림이 꺼져 있습니다"와 "시스템 설정 열기" 버튼이 보인다.
4. **알림을 눌렀을 때**: 앱이 앞으로 온다(특정 할 일로 이동하지 않음). 앱이 앞에 있을 때도 배너를 띄운다.
5. **알림 끄기 스위치 없음**: 설정에는 시각만 둔다. 끄려면 macOS 시스템 설정 → 알림에서 끈다 (설계에 없는 기능을 늘리지 않음).

## Global Constraints

- 최소 macOS 26.0. `.xcodeproj`는 직접 수정하지 않는다. 폴더 동기화라 파일만 만들면 된다. Capability·Entitlement도 추가하지 않는다(로컬 알림은 필요 없음).
- SwiftData 모델 속성을 바꾸지 않는다. 바꿔야 하면 멈추고 묻는다.
- 색·글자·간격은 `docs/design-tokens.md` 값만 쓴다. 강조색은 라벤더 `#5E6AD2`(`Theme.accent`) 하나뿐이다. 설정 창의 설명 글은 `Typography.caption` + `Theme.subtle` (계획 4의 Quick Entry 설명과 같은 모양).
- 알림 시각 저장: `UserDefaults` 키 `"deadlineReminderMinutes"`(`DeadlineReminders.minutesKey`), 값은 자정부터 지난 분(Int). 기본값 540(오전 9시, `DeadlineReminders.defaultMinutes`).
- 알림 식별자는 `"deadline-YYYY-MM-DD"`(`DeadlineReminders.idPrefix` = `"deadline-"`). 다시 예약할 때는 이 접두어를 가진 대기 알림만 지운다.
- 한 번에 예약하는 알림은 가까운 날부터 최대 60개(`DeadlineReminders.maxCount`). macOS의 앱당 대기 알림 한도(64)를 넘지 않기 위해서다.
- 날짜는 그날 0시로 저장돼 있다(`DayNormalizer.startOfDay`). 알림 시각 = 마감일 0시 + 설정 분.
- 코드 규칙: `Models/`와 `Logic/`은 AppKit도 UserNotifications도 import하지 않는다. `Features/Notifications/`는 AppKit을 쓰지 않는다. 설계 문서에 없는 기능은 추가하지 않는다. 낯선 Swift/SwiftUI/UserNotifications 패턴에는 짧은 한국어 주석. 커밋 메시지는 한국어.
- 샘플 저장소는 `#if DEBUG` 안에서만 존재한다. 실제 저장소(기본 경로)에는 절대 샘플을 넣지 않는다.
- 테스트: 스위트는 `@MainActor`. 컨테이너는 지역 변수로 붙잡는다(`let container = try AppSchema.makeContainer(inMemory: true); let context = container.mainContext`). 날짜는 `ToDoDoTests/TestDates.swift`의 `testCalendar`와 `day(_:_:_:hour:)`.
- 테스트 명령: `xcodebuild -scheme ToDoDo -destination 'platform=macOS' -derivedDataPath build/DerivedData test -only-testing:ToDoDoTests 2>&1 | grep -E "Test run with|TEST SUCCEEDED|TEST FAILED|error:" | tail -5` (Swift Testing 결과는 "Test run with N tests" 줄로 확인한다).

## Review Focus

1. **마감을 바꾸거나 할 일을 완료·삭제하면** 옛 날짜의 알림이 남지 않는다. 통째로 다시 예약하는 구조가 이를 보장하고, 작업 1의 "완료·마감 없음 제외" 테스트와 작업 6의 앱 확인이 묶는다.
2. **Quick Entry로 넣은 마감**도 메인 창이 닫혀 있을 때 예약된다. 작업 2가 창이 아닌 `ModelContext.didSave`에 붙고, 작업 6에서 확인한다.
3. **알림 시각을 바꾸면** 이미 예약된 알림이 새 시각으로 옮겨진다. 작업 1의 "17:30" 테스트와 작업 2의 설정 변경 감지, 작업 6의 확인이 묶는다.
4. **자정·시각 경계**: 오늘 마감, 알림 시각 1분 전이면 예약되고 정각이거나 지났으면 빠진다. 지난 마감은 빠진다. 작업 1 테스트.
5. **할 일 수가 많을 때**: 마감 날짜가 61일 이상 흩어져 있어도 가까운 60개만 예약한다. 작업 1 테스트. 1,000개에서 계획 계산이 느리지 않은지는 작업 4의 가드 테스트.

---

### Task 1: 마감 알림 규칙

**Files:**
- Create: `ToDoDo/Logic/DeadlineReminders.swift`
- Test: `ToDoDoTests/DeadlineRemindersTests.swift`

**Interfaces:**
- Consumes: `TodoItem`(`deadline`, `isCompleted`, `displayTitle`), `TodoSort.sorted(_:)`
- Produces:
  ```swift
  struct DeadlineReminder: Equatable {
      let id: String        // "deadline-2026-12-04"
      let fireDate: Date    // 마감일 0시 + minutes
      let title: String     // "오늘 마감"
      let body: String      // "A" / "A, B" / "A, B 외 N개"
  }
  enum DeadlineReminders {
      static let idPrefix = "deadline-"
      static let minutesKey = "deadlineReminderMinutes"
      static let defaultMinutes = 540
      static let maxCount = 60
      static func plan(items: [TodoItem], now: Date, minutes: Int, calendar: Calendar) -> [DeadlineReminder]
      /// 설정 화면 DatePicker용: 분 ↔ 그날의 시각
      static func date(fromMinutes minutes: Int, on day: Date, calendar: Calendar) -> Date
      static func minutes(from date: Date, calendar: Calendar) -> Int
  }
  ```

- [ ] **Step 1: 실패하는 테스트 작성** — `@MainActor struct DeadlineRemindersTests`, 할 일은 메모리 컨테이너에 넣어 만든다(마감은 `day(y,m,d,hour: 0)`).
  - `완료와_마감없음은_제외`: 마감 12/4 미완료 1개, 마감 12/4 완료 1개, 마감 없는 1개, now = 12/3 10:00 → 결과 1개, body는 미완료 제목.
  - `같은날은_하나로_묶음`: 12/4 마감 "보통"(priority .medium) "A", "높음"(.high) "B" → 1개, body `"B, A"` (TodoSort 순서: 중요도 높은 것 먼저).
  - `세개부터_외_N개`: 같은 날 3개(같은 중요도, `createdAt`을 1초씩 늦게 직접 지정해 A→B→C) → body `"A, B 외 1개"`. 5개면 `"A, B 외 3개"`.
  - `시각과_식별자`: 마감 12/4, minutes 540 → `fireDate == testCalendar.date(from: 2026-12-04 09:00)`, `id == "deadline-2026-12-04"`, `title == "오늘 마감"`.
  - `설정시각_반영`: minutes 1050 → fireDate 12/4 17:30.
  - `오늘_마감_경계`: 마감 12/3, now 12/3 08:59 → 1개. now 12/3 09:00 → 0개. 마감 12/2(지남), now 12/3 08:00 → 0개.
  - `가까운_60개만`: 12/4부터 하루씩 61일치 마감 → 60개, 첫 id `"deadline-2026-12-04"`, fireDate 오름차순, 마지막 날(61번째) 없음.
  - `제목없음_표시`: 제목 `"  "` → body `"제목 없음"`.
  - `분_변환`: `minutes(from: 12/3 17:30) == 1050`, `date(fromMinutes: 540, on: 12/3 15:00)` == 12/3 09:00.
- [ ] **Step 2: 실패 확인** — 테스트 명령. Expected: `DeadlineReminders` 없음으로 빌드 실패.
- [ ] **Step 3: `Logic/DeadlineReminders.swift` 구현** — 미완료·마감 있는 것을 `calendar.startOfDay(for: deadline)`로 묶고, 날마다 `fireDate = calendar.date(byAdding: .minute, value: minutes, to: day)`; `fireDate > now`인 것만, fireDate 오름차순, `prefix(maxCount)`. 본문은 그날 할 일을 `TodoSort.sorted`로 정렬한 `displayTitle`들: 1~2개는 `", "`로 잇고, 3개 이상이면 앞 2개 + `" 외 \(n - 2)개"`. id의 날짜는 `calendar.dateComponents([.year, .month, .day], from:)`로 `String(format: "%04d-%02d-%02d", ...)`.
- [ ] **Step 4: 통과 확인** — 테스트 명령. Expected: 전체 통과(기존 116개 + 새 테스트).
- [ ] **Step 5: 커밋** — `git add ToDoDo/Logic/DeadlineReminders.swift ToDoDoTests/DeadlineRemindersTests.swift && git commit -m "feat: 마감 알림 계획 규칙(날짜별 묶기·시각·60개 제한)"`

### Task 2: 알림 예약 담당

**Files:**
- Create: `ToDoDo/Features/Notifications/DeadlineNotifier.swift`
- Modify: `ToDoDo/ToDoDoApp.swift` (`ToDoDoApp` 구조체만: 저장 속성과 init)

**Interfaces:**
- Consumes: 작업 1의 `DeadlineReminders.plan`, `minutesKey`, `defaultMinutes`, `idPrefix`
- Produces: `final class DeadlineNotifier: NSObject, UNUserNotificationCenterDelegate` — `init(container: ModelContainer)`, `func start()`. 다른 작업은 이 객체를 직접 부르지 않는다.

- [ ] **Step 1: `DeadlineNotifier` 구현**
  - `start()`: `UNUserNotificationCenter.current().delegate = self`, 권한 요청 `requestAuthorization(options: [.alert, .sound])`(이미 정했으면 시스템이 다시 묻지 않는다), 바로 한 번 `scheduleSoon()`. 그리고 두 알림을 구독한다: `ModelContext.didSave`(어느 컨텍스트든), `UserDefaults.didChangeNotification`(이 경우는 `minutesKey` 값이 지난번과 다를 때만).
  - `scheduleSoon()`: 진행 중인 대기 `Task`를 취소하고 0.5초 뒤 `reschedule()`. 저장이 연달아 와도 한 번만 예약한다.
  - `reschedule()`: `container.mainContext`에서 `FetchDescriptor<TodoItem>(predicate: #Predicate { $0.deadline != nil && $0.completedAt == nil })`. 분은 `UserDefaults.standard.object(forKey:) as? Int ?? defaultMinutes`. `plan(items:now: .now, minutes:, calendar: .current)`. 대기 알림 중 id가 `idPrefix`로 시작하는 것을 지우고, 계획마다 `UNMutableNotificationContent`(title, body, `sound = .default`) + `UNCalendarNotificationTrigger(dateMatching: [.year, .month, .day, .hour, .minute] 성분, repeats: false)`로 추가한다. 권한이 없어도 예약 호출은 해 둔다(나중에 허용하면 바로 동작).
  - 델리게이트 `userNotificationCenter(_:willPresent:) async -> UNNotificationPresentationOptions`는 `[.banner, .sound]`를 돌려준다. 시스템이 아무 스레드에서나 부르므로 `nonisolated`로 둔다(기본 액터가 MainActor인 프로젝트). 알림을 눌렀을 때의 처리는 넣지 않는다(시스템이 앱을 앞으로 가져온다).
- [ ] **Step 2: `ToDoDoApp`에 연결** — `private let notifier: DeadlineNotifier` 저장 속성, init에서 `DeadlineNotifier(container: container)`를 만들고 `start()`.
- [ ] **Step 3: 빌드와 테스트** — 테스트 명령. Expected: 빌드 성공, 전체 통과(이 작업에는 새 단위 테스트가 없다. 예약 동작은 작업 6에서 앱으로 확인).
- [ ] **Step 4: 커밋** — `git add ToDoDo/Features/Notifications ToDoDo/ToDoDoApp.swift && git commit -m "feat: 저장·설정 변경 때 마감 알림 다시 예약"`

### Task 3: 설정 창 알림 구역

**Files:**
- Modify: `ToDoDo/Features/Settings/SettingsView.swift`

**Interfaces:**
- Consumes: `DeadlineReminders.minutesKey`, `defaultMinutes`, `date(fromMinutes:on:calendar:)`, `minutes(from:calendar:)`
- Produces: 없음

- [ ] **Step 1: "알림" Section 추가** (Quick Entry와 외관 사이, header `Text("알림")`)
  - `@AppStorage(DeadlineReminders.minutesKey) private var reminderMinutes = DeadlineReminders.defaultMinutes`.
  - `DatePicker("마감 알림 시각", selection: <분 ↔ Date 바인딩>, displayedComponents: .hourAndMinute)`. 바인딩은 `Binding(get:set:)`으로 작업 1의 두 변환 함수를 쓴다(`on: .now`, `calendar: .current`).
  - 설명 `Text("마감일에 이 시각, macOS 알림으로 알려 줍니다.")` — `Typography.caption`, `Theme.subtle`.
  - 권한 상태: `@State private var notificationsDenied = false`. `.task { notificationsDenied = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .denied }`. 참이면 `Text("알림이 꺼져 있습니다.")`(caption·subtle)와 `Button("시스템 설정 열기")` — `openURL(URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension")!)` (`@Environment(\.openURL)`).
- [ ] **Step 2: 빌드와 테스트** — 테스트 명령. Expected: 전체 통과.
- [ ] **Step 3: 커밋** — `git add ToDoDo/Features/Settings/SettingsView.swift && git commit -m "feat: 설정에 마감 알림 시각 추가"`
- [x] **Step 4 (컨트롤러, 병합 후)**: Xcode MCP로 `SettingsView` 다크·라이트 프리뷰를 렌더링했다. 마감 알림 섹션의 기본 시각 09:00 표시와 정렬을 확인했다.

### Task 4: 1,000개 성능 점검

**Files:**
- Create: `ToDoDo/Features/Preview/SampleData.swift`
- Create: `ToDoDoTests/SampleDataTests.swift`, `ToDoDoTests/PerformanceTests.swift`
- Modify: `ToDoDo/ToDoDoApp.swift` (`ToDoDoApp.init`만)

**Interfaces:**
- Consumes: `AppSchema.makeContainer(url:)`, `SearchMatcher.items(matching:in:limit:)`, `TaskListSections.make(selection:items:groups:tags:rules:dueText:)`, `ListRules(today:calendar:)`, `DueText(today:calendar:)`, `DeadlineReminders.plan`
- Produces:
  ```swift
  #if DEBUG
  enum SampleData {
      /// 저장소가 비어 있을 때만 그룹 5개, 태그 10개, 할 일 count개를 넣고 저장한다. 넣었으면 true.
      static func seedIfEmpty(count: Int, in context: ModelContext, now: Date, calendar: Calendar) throws -> Bool
  }
  #endif
  ```

- [ ] **Step 1: 실패하는 테스트 작성**
  - `SampleDataTests.천개_생성`: 빈 메모리 컨테이너에 `seedIfEmpty(count: 1000, …)` → true, `TodoItem` 1000개, `TodoGroup` 5개, `TodoTag` 10개. 완료한 것·고정한 것·마감 있는 것·그룹 없는 것·하위 할 일 있는 것이 각각 1개 이상.
  - `SampleDataTests.두번째는_건너뜀`: 한 번 더 부르면 false, 개수 그대로.
  - `PerformanceTests` (1,000개 시드 후 `ContinuousClock`로 잰다. 기준은 넉넉하게 잡아 흔들리지 않게):
    - `검색_빠름`: `SearchMatcher.items(matching: "샘플 1", in: items)` < 0.1초
    - `오늘_다가오는일_빠름`: `.smart(.today)`, `.smart(.upcoming)` 각각 `TaskListSections.make` < 0.1초
    - `알림계획_빠름`: `DeadlineReminders.plan` < 0.1초
- [ ] **Step 2: 실패 확인** — 테스트 명령. Expected: `SampleData` 없음으로 빌드 실패.
- [ ] **Step 3: `SampleData` 구현** — 정해진 규칙으로 만든다(난수 없이, i = 0..<count): 제목 `"샘플 할 일 \(i)"`, i%3==0이면 메모 `"메모 \(i)"`, When은 i%7에 따라 오늘 기준 -3~+30일 중 하나 또는 없음, i%5==0이면 마감(오늘 기준 0~20일), 중요도 `i % 4`, i%50==0이면 고정, i%4==0이면 완료(`completedAt`), 그룹은 `i % 6`(5는 미분류), i%3==0이면 태그 1~2개, i%10==0이면 하위 할 일 3개. 날짜는 `DayNormalizer.startOfDay`. 마지막에 `context.save()`.
- [ ] **Step 4: 통과 확인** — 테스트 명령. Expected: 전체 통과.
- [ ] **Step 5: DEBUG 샘플 저장소 연결** — `ToDoDoApp.init`에서 `#if DEBUG`이고 `UserDefaults.standard.bool(forKey: "sampleStore")`이면 `AppSchema.makeContainer(url: URL.applicationSupportDirectory.appending(path: "ToDoDo-sample.store"))`로 만들고 `SampleData.seedIfEmpty(count: 1000, …)`를 부른다. 이때는 `notifier.start()`를 부르지 않는다(샘플 마감이 실제 알림을 덮어쓰지 않게). 실행: `open build/DerivedData/Build/Products/Debug/ToDoDo.app --args -sampleStore YES` (스킴 편집 없이 실행 인수로 켠다).
- [ ] **Step 6: 커밋** — `git add ToDoDo/Features/Preview/SampleData.swift ToDoDoTests/SampleDataTests.swift ToDoDoTests/PerformanceTests.swift ToDoDo/ToDoDoApp.swift && git commit -m "test: 1,000개 샘플 저장소와 성능 가드 테스트"`
- [ ] **Step 7 (컨트롤러, 병합 후)**: 실제 앱을 끈 상태에서 샘플 저장소로 실행해 확인하고 결과(수치·체감)를 원장에 적는다.
  - 실행 후 1초 안에 ⌘N으로 입력 가능 (설계 목표).
  - ⌘1~⌘4, 그룹 전환이 기다림 없이 바뀜. ⌘K에 한 글자씩 칠 때 결과가 바로 바뀜. ↑↓·Space 반응.
  - 목표를 못 맞추면 `xctrace` Time Profiler로 원인을 찾고 수정 작업을 따로 낸다. 먼저 의심할 곳: `SearchMatcher.items`의 정렬 비교마다 `inTitle`을 다시 계산하는 것(한 번만 계산해 두기), `SearchPalette`에서 `results`가 한 화면에 두 번 계산되는 것, `TaskListSections.make` 안의 반복 필터.

**검증 기록 (2026-12-03, `93eb374`)** — `SampleDataTests`와 `PerformanceTests` 5개 통과. 할 일 1,000개에서 검색, 오늘·다가오는 일 목록 생성, 마감 알림 계획이 각각 100ms 기준을 충족했다. 별도 번들 ID의 Debug 앱을 샘플 모드로 실행해 샘플 저장소에 1,000개가 생성된 것을 확인했다. 같은 환경에서 `⌘N`으로 새 할 일을 만들고 한글 제목을 저장했다. 앱 시작 후 입력 가능 시점과 화면 반응성은 측정하지 않았다.

### Task 5: .dmg 만들기 스크립트

**Files:**
- Create: `scripts/make-dmg.sh` (실행 권한 `chmod +x`)
- Modify: `.gitignore` (`dist/` 추가)

**Interfaces:** 없음 (다른 작업과 독립)

- [ ] **Step 1: 스크립트 작성** — `set -euo pipefail`, 저장소 루트로 이동, 맨 위 주석에 용도와 "새 Mac에서 처음 열 때: 시스템 설정 → 개인정보 보호 및 보안 → 그래도 열기"를 한국어로 적는다. 순서:
  1. 버전: `xcodebuild -scheme ToDoDo -configuration Release -showBuildSettings`에서 `MARKETING_VERSION` 값을 읽는다(지금 `1.0`).
  2. archive: `xcodebuild archive -scheme ToDoDo -configuration Release -destination 'generic/platform=macOS' -archivePath build/Release/ToDoDo.xcarchive CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM=` (Developer Program 미가입이라 로컬 서명 `-`로 고정한다).
  3. Xcode의 "Copy App"과 같은 일: `build/Release/ToDoDo.xcarchive/Products/Applications/ToDoDo.app`을 비운 `build/dmg-staging/`에 복사하고, 같은 폴더에 `/Applications` 바로가기(`ln -s /Applications`)를 둔다.
  4. `mkdir -p dist && hdiutil create -volname ToDoDo -srcfolder build/dmg-staging -ov -format UDZO "dist/ToDoDo-$VERSION.dmg"`.
  5. 마지막에 만든 파일 경로와 "처음 열 때 그래도 열기" 안내를 출력한다.
- [x] **Step 2: 실행 확인** — `93eb374` 임시 복사본에서 `scripts/make-dmg.sh`로 Release 아카이브와 `ToDoDo-1.0.dmg`를 생성했다. 체크섬, 읽기 전용 마운트, 앱 서명, `Applications` 바로가기, Apple Silicon·Intel 바이너리, 앱 아이콘 리소스를 확인하고 분리했다. `hdiutil`의 기존 명령 구문에 대한 사용 중단 예고가 출력됐다.
- [ ] **Step 3: 커밋** — `git add scripts/make-dmg.sh .gitignore && git commit -m "chore: .dmg 만들기 스크립트"`

### Task 6: 마무리 (컨트롤러)

- [ ] **Step 1: 전체 테스트** — 테스트 명령. Expected: 전체 통과.
- [ ] **Step 2: 앱에서 알림 확인** (Xcode로 실행, 실제 저장소)
  1. 처음 실행 때 알림 권한 창이 뜬다 → 허용.
  2. 설정(⌘,)에서 알림 시각을 지금부터 2분 뒤로 바꾸고, 할 일 하나에 오늘 마감을 준다 → 그 시각에 "오늘 마감" 배너가 뜬다(앱이 앞에 있어도).
  3. 다시 2분 뒤로 맞추고 그 할 일을 완료한다 → 알림이 오지 않는다.
  4. Quick Entry로 오늘 마감 할 일 두 개를 넣고 메인 창을 닫은 채 기다린다 → 알림 하나에 두 제목이 나온다.
  5. 시각을 오전 9시로 되돌리고, 테스트 할 일을 지운다.
- [ ] **Step 3: .dmg 설치 확인** — `dist/ToDoDo-1.0.dmg`를 열어 앱을 `/Applications`에 끌어 넣고 실행한다. 이 Mac에서는 개발 빌드와 같은 번들 ID라 같은 데이터가 보인다. 다른 Mac 설치는 Leo가 직접 한다.
- [ ] **Step 4: 마무리** — 최종 전체 브랜치 검토, 브랜치 병합은 Leo에게 묻고 한다. 푸시하지 않는다.
