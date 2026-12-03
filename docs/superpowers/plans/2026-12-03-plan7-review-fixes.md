# 계획 7 — 외부 리뷰 지적 수정 (저장 실패 · 알림 · 시간대 · 태그 · 선택 · 달력 커서)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 외부 리뷰(Codex)가 지적한 6가지와 같은 부류의 추가 발견을 고쳐, 저장·조회가 실패해도 데이터와 알림이 조용히 사라지지 않고, 시간대·서머타임이 바뀌어도 날짜와 알림 시각이 그대로이며, 단축키와 달력 Return이 화면에 보이는 대상만 바꾸게 한다.

**Architecture:** 계획 1~6 구조를 따른다. 판단 규칙은 `Logic/`의 순수 함수로 두고 테스트한다. 저장은 새 `Logic/Persistence`의 한 통로로 모아, 실패를 `Bool`로 돌려주고 알림(Notification)을 보낸다. `RootView`가 그 알림을 받아 목록 아래 토스트로 "저장하지 못했습니다"를 띄운다. Quick Entry만은 예외다. 실패를 `throw`로 받아 창을 열어 둔 채 입력을 지킨다. 테스트에서는 `context.save()`를 일부러 실패시킬 수 없으므로 저장(`commit`)과 조회(`fetchItems`)를 클로저로 주입받는다(기본값은 실제 동작). 알림 예약은 "전부 지우고 다시 등록"을 "바뀐 것만 갱신"으로 바꾼다. 무엇을 지우고 더할지는 순수 함수 `ReminderSync.diff`가 정한다. 시간대가 바뀌면 저장된 날짜를 새 시간대의 같은 연·월·일 0시로 옮긴다(기본 안, 모델 변경 없음).

**Tech Stack:** Swift 5 모드(기본 액터 MainActor), SwiftUI, SwiftData, UserNotifications(`Features/Notifications` 안에서만), Swift Testing, macOS 26.0+. 새 외부 의존성 없음.

**Spec:** `docs/superpowers/specs/2026-12-02-todo-app-design.md` ("알림", "데이터 저장", "구현 방침", "테스트 범위") · 토큰: `docs/design-tokens.md` · 이전 계획: `docs/superpowers/plans/2026-12-03-plan5-reminders-perf-dmg.md`, `2026-12-03-plan6-calendar-appicon.md`

## 리뷰 검증 결과 (계획 작성 전에 코드로 확인함, main `d883ced` 기준)

| # | 리뷰 주장 | 판정 | 근거 |
| --- | --- | --- | --- |
| 1 | Quick Entry 저장이 실패해도 창이 닫힌다 | **확인됨** (결과 해석은 조금 과장) | `QuickEntryDraft.swift:34-39` 실패해도 `assertionFailure`만 하고 `return item`. `QuickEntryView.swift:163-164` 반환값을 보지 않고 `onClose()`. 다만 새 할 일은 `mainContext`에 끼워진 채 남으므로 다음 저장이 성공하면 뒤늦게 저장될 수 있다. 입력이 "반드시 사라진다"기보다 **아무 표시 없이 저장 여부가 불확실해진다**. 같은 경로: `AppState.swift:85-96, 124-129, 204-210`, `ItemDeletion.swift:98-104`, `DetailView.swift:79-85` |
| 2 | 조회 실패 시 대기 알림이 전부 지워진다 / 매번 전체 삭제 후 재등록 | **확인됨** | `DeadlineNotifier.swift:70` `(try? fetch) ?? []` → 빈 계획 → `:78-84` 접두어 알림 전부 삭제. 성공해도 `:84` 전부 삭제 후 `:86-100` 하나씩 `add`. 그 사이 취소(`:87`)나 종료가 끼면 일부만 남는다 |
| 3a | 시간대가 바뀌면 마감 날짜가 바뀐다 | **확인됨** | 날짜는 저장 시점 시간대의 0시 순간값(`QuickDate.swift:26-29`, `DateFieldButton.swift:60`). 읽을 때 현재 시간대 `startOfDay`(`DeadlineReminders.swift:21`, `DueText.swift:42-45`). 재현: 서울 12/10 0시 = `2026-12-09T15:00Z` → 뉴욕 달력 `startOfDay` = **12/9** (아래 스크립트 결과) |
| 3b | 서머타임 전환일 알림이 한 시간 어긋난다 | **확인됨** (한국 시간대에선 안 생김) | `DeadlineReminders.swift:25` `date(byAdding: .minute, value: minutes, to: dayStart)`은 절대 시간 540분을 더한다. 재현(뉴욕, 9시 설정): 2027-03-14 → **10:00**, 2026-11-01·2027-11-07 → **8:00**. `bySettingHour:9`로 계산하면 셋 다 9:00. 같은 계산이 `DeadlineReminders.date(fromMinutes:)`(`:39-41`, 설정 창)에도 있다 |
| 4 | 할 일 하나 삭제 시 다른 할 일의 태그까지 사라질 수 있다 | **확인됨** (발생 조건 드묾) | `ItemDeletion.swift:51` 조회 실패 → `others = []` → `:52-54` 이 할 일의 태그 전부가 "미사용" → `:56-58` 삭제 → `:59` 저장 성공 시 다른 할 일의 태그도 `.nullify`로 떨어진다. `TodoItem.swift`는 관계 규칙(`:15-16`) 설명일 뿐 고칠 곳은 아니다 |
| 5 | 목록을 바꾼 뒤 단축키가 이전 목록의 할 일을 고친다 | **확인됨** | `RootView.swift:106-110` `showList`가 `selectedItemID`를 그대로 둔다. 사이드바 클릭(`SidebarView.swift:46,64,75,133,174`)도 같다. `:90-95` `selectedItem()`은 저장소 전체에서 ID로 찾고, `:114` `hasSelection`도 ID만 본다 → ⌘T·⌘D·⌘P·⌘⇧M이 A를 바꾼다. 상세 패널(`DetailView.swift:12-15`)도 계속 A를 보여 준다(완전히 "안 보이는" 건 아님). 목록 키(Space·⌘⌫)는 보이는 구역에서 찾으므로(`TaskListView.swift:241-247`) 안전하다 |
| 6 | ‹ ›로 달을 넘기면 Return이 보이지 않는 날짜를 확정한다 | **확인됨** (계획 6의 의도된 결정이 낳은 결과) | worktree `ToDoDo-calendar` `MonthCalendarView.swift:90-94` 달만 넘기고 커서 유지(주석 "커서는 그대로 둔다"), `:67-70` Return은 무조건 `onPick(cursor)`. 계획 6 `:116`이 이렇게 정했고 Return 경우는 다루지 않았다 |

재현 스크립트(`swift`로 실행, 결과 그대로):

```
saved: 2026-12-09T15:00:00Z | seoul: 2026-12-10 0:00 Asia/Seoul | ny startOfDay: 2026-12-9 0:00 America/New_York
NY 2027-3-14: +540min -> 2027-3-14 10:00 | bySettingHour -> 2027-3-14 9:00
NY 2026-11-1: +540min -> 2026-11-1 8:00 | bySettingHour -> 2026-11-1 9:00
NY 2027-11-7: +540min -> 2027-11-7 8:00 | bySettingHour -> 2027-11-7 9:00
NY 2026-12-4: +540min -> 2026-12-4 9:00 | bySettingHour -> 2026-12-4 9:00
```

### 같은 부류 전수 점검 (실패를 삼키는 곳, 미리보기 제외)

| 위치 | 패턴 | 결과 | 이 계획에서 |
| --- | --- | --- | --- |
| `QuickEntryDraft.swift:34-38` | save 실패 → assertionFailure | 창 닫힘, 표시 없음 | 작업 1 |
| `TagEditing.swift:52` | `(try? fetch TodoTag) ?? []` | **리뷰 누락.** 조회 실패 시 같은 이름 태그가 하나 더 생긴다(Quick Entry·태그 편집기) | 작업 1 |
| `AppState.swift:91-95, 125-129, 204-209` | save 실패 → assertionFailure | 완료·삭제·⌘N·오늘로·고정·그룹 삭제 실패가 안 보임 | 작업 2 |
| `ItemDeletion.swift:98-103` | 같음 | 삭제·되살리기 실패가 안 보임 | 작업 2 |
| `DetailView.swift:79-84`, `TagEditor.swift:61-66`, `SubtaskEditor.swift:123-128, 247-252`, `GroupRow.swift:167-172`, `SidebarView.swift:235-240` | 같음 | **리뷰 누락(같은 부류).** 상세 편집·태그·하위 할 일·그룹 이름·끌어 옮기기 실패가 안 보임 | 작업 2 |
| `ItemDeletion.swift:51` | `(try? fetch TodoItem) ?? []` | 다른 할 일의 태그 삭제 | 작업 3 |
| `ItemDeletion.swift:82` | `(try? fetch TodoTag) ?? []` | **리뷰 누락.** 되돌리기 때 태그가 중복 생성될 수 있다 | 작업 3 |
| `DeadlineNotifier.swift:70` | `(try? fetch) ?? []` | 대기 알림 전부 삭제 | 작업 4 |
| `DeadlineNotifier.swift:99` | `try? await center.add` | 권한 없음 외의 실패도 조용히 버림. 계획 5가 의도한 동작이라 유지하되, 다음 동기화가 빠진 것을 다시 더하도록 작업 4의 diff가 보완한다 | 작업 4 (간접) |
| `AppState.swift:23`, `DeadlineNotifier.swift:71`, `QuickEntryView.swift:32` | `Calendar.current` 값을 붙잡아 둠 | **리뷰 누락.** 앱이 켜진 채 시간대가 바뀌면 `AppState.calendar`가 옛 시간대로 남는다. 알림도 다음 저장 전까지 다시 짜지 않는다 | 계획 8 (안 0으로 이번엔 제외) |
| `RootView.swift:84` | 종료 직전 `try? save()` | 종료 중이라 보여 줄 곳이 없다. 유지 | 제외 |
| `RootView.swift:94`, `AppState.swift:201`, `SidebarView.swift:224` | `(try? fetch)?.first` | 실패하면 "없음"으로 보고 아무것도 안 함. 데이터는 안전 | 제외 |
| `DeadlineNotifier.swift:27, 58`, `GroupRow.swift:200,210`, `SubtaskEditor.swift:262,272`, `ItemDrag.swift:9,19`, `TaskListView.swift:209` | 권한 요청·sleep·끌기 인코딩 | 실패해도 동작만 취소됨. 유지 | 제외 |

## 범위

- **포함**: 위 표의 "작업 N" 항목 전부. 저장 실패 문구 토스트 1종과 Quick Entry 안내 줄 문구 1종(설계 범위 안의 최소 UI).
- **하지 않음**: 저장 실패 시 화면 상태 되돌리기(Leo 확인 2), 오류 기록 파일·리포트 전송(설계 "100% 로컬, 오류 리포트 없음"), 알림 예약 실패 재시도 루프, 시간대 처리를 위한 모델 변경(Leo 확인 1에서 안 3을 고르면 따로 계획 8로).

## 실행 순서

- **선행 조건**: 아래 브랜치 넷은 2026-12-03 main에 병합 완료(`2cd8bef`). 기록으로 남긴다 — 순서: `fix/row-focus-ring` → `feat/inline-title-edit`(앞 브랜치를 포함) → `feat/plan6-appicon` → `feat/plan6-calendar-appicon`(다른 에이전트의 달력 시인성 작업이 끝난 뒤). 이 계획의 작업 2·7은 `TaskListView.swift`를, 작업 8은 `MonthCalendarView.swift`를 고치는데, 두 파일 모두 위 브랜치들이 크게 바꿨다. 병합 전에 시작하면 작업 2·7·8을 뒤로 미룬다(아래 "병합 전에 가능").
- 브랜치 (Leo 결정 2026-12-03: 브랜치를 나눠 병렬로): 모두 main에서 따고, 각자 worktree에서 작업한다. 파일이 겹치지 않게 묶었다.
  - `fix/plan7-save-failure` — 작업 1 → 2 → 3 (저장 통로 `Persistence`를 함께 쓰고 `TagEditing`·`ItemDeletion`이 겹침)
  - `fix/plan7-reminders` — 작업 4 ‖ 5 (`DeadlineNotifier`·`DeadlineReminders`·`ReminderSync`)
  - `fix/plan7-selection` — 작업 7 (`TaskListView`·`KeyboardNavigation`)
  - `fix/plan7-calendar-cursor` — 작업 8 (`MonthGrid`·`MonthCalendarView`, 계획 6 문서 결정 변경 포함)
  - 병합 순서(Leo 확인 후): save-failure → reminders → selection → calendar-cursor. 작업 2와 7이 둘 다 `TaskListView`를 건드리면 selection을 save-failure 뒤에 병합하며 충돌을 푼다.
- 순서 (‖ = 파일이 겹치지 않아 병렬 가능):
  1. **작업 1 ‖ 4 ‖ 5** — 1: Quick Entry 저장 실패(P1). 4: 알림 동기화(P2). 5: 서머타임 알림 시각(P2). 4는 새 파일 `ReminderSync.swift`와 `DeadlineNotifier`, 5는 `DeadlineReminders.swift`만 건드린다.
  2. **작업 2** — 메인 창 저장 실패 표시(P1). 작업 1의 `Persistence`를 쓴다.
  3. **작업 3 ‖ 7 ‖ 8** — 3: 태그 정리 안전(P2, `ItemDeletion`이라 2 다음). 7: 목록 전환 시 선택 정리(P2). 8: 달력 커서(P3). 7은 `TaskListView`를 2 다음에 고친다.
  4. ~~작업 6~~ — Leo 확인 1 = 안 0으로 이번 계획에서 뺀다.
  5. **작업 9** — 마무리.
- **병합 전에 가능**: 작업 1·3·4·5·6은 위 브랜치들과 파일이 겹치지 않거나(`AppState`의 겹침은 inline-title이 속성·함수를 덧붙인 정도) 충돌이 작다. 작업 2는 `TaskListView`의 토스트 부분만 고치므로 inline-title과 겹치는 줄은 없다(추정. 병합 시 확인). 작업 7은 inline-title 병합 후, 작업 8은 달력 브랜치 병합 후에 한다.

## Leo 확인 필요 (기본값으로 진행, 바꾸려면 실행 전에 알려 주기)

1. **시간대 처리 방식** — **결정(2026-12-03): 안 0.** 이번엔 서머타임 알림 시각(작업 5)만 고치고 작업 6은 하지 않는다. "시간대를 옮기면 날짜가 하루 어긋날 수 있음"은 알려진 제약으로 둔다. 제대로 된 해결은 CloudKit을 켤 때 안 3(연월일 정수 속성)으로 계획 8에서 한다. 이유: 서울에서 혼자 쓰는 앱이라 시간대 이동이 드물고, 안 1(일괄 이동)은 나중에 여러 기기가 다른 시간대에서 같은 데이터를 쓰면 기기마다 날짜를 옮겨 충돌할 수 있다. (아래 표는 검토 기록)

   | 안 | 내용 | 모델 변경 | 기존 데이터 이행 | 장단점 |
   | --- | --- | --- | --- | --- |
   | **안 1 (기본·추천)** 시간대가 바뀌면 다시 맞추기 | 마지막 시간대 ID를 `UserDefaults`(`"lastTimeZoneID"`)에 둔다. 앱 시작·`NSSystemTimeZoneDidChange` 때 다르면 모든 `whenDate`·`deadline`을 "옛 시간대의 연·월·일 → 새 시간대의 그날 0시"로 옮기고 한 번에 저장. 저장이 성공해야 ID를 갱신 | 없음 | 필요 없음(첫 실행 때 지금 시간대를 기록) | 고칠 곳이 한 군데, 나머지 날짜 코드는 그대로. 단, Mac 한 대·로컬 저장 전제라 나중에 CloudKit으로 여러 기기가 다른 시간대에서 같은 데이터를 쓰면 다시 설계해야 한다 |
   | 안 2 저장 규칙을 "UTC 기준 그날"로 고정 | 같은 `Date` 속성에 연·월·일을 UTC 0시(또는 정오)로 저장하고, 읽는 곳마다 UTC 연·월·일 → 현지 0시로 바꾼다 | 없음 | 필요(한 번 변환 + 완료 깃발) | 기기·시간대와 무관. 대신 날짜를 읽는 곳 전부(`ListRules`, `DueText`, `DeadlineReminders`, `ItemActions`, `QuickDate`, `DayNormalizer`, `DateFieldButton`, `MonthCalendarView`, `AppState.makeNewItem`, 샘플·미리보기, 테스트)를 바꿔야 해 한 곳만 빠져도 하루 어긋남이 생긴다 |
   | 안 3 연월일 정수 속성 추가 | `whenDay: Int?`, `deadlineDay: Int?`(20261210) 추가. 선택적이라 CloudKit 제약(선택적·기본값, unique 없음)에 맞다 | **있음** | 필요. `SchemaV1.swift` 주석대로 V1 모델을 먼저 얼리고 `SchemaV2` + 사용자 정의 이행 단계(현재 시간대로 채움) | 가장 정확하고 CloudKit·iPhone에도 맞다. 비용·위험이 가장 크다. 계획 8로 분리 |
   | 안 0 이번엔 서머타임만 | 작업 6을 빼고 "시간대 이동 시 하루 어긋남"을 알려진 제약으로 둔다 | 없음 | 없음 | 서울에서만 쓰면 생기지 않는다(한국은 서머타임·시간대 변경 없음). 해외 출장이 잦으면 부족 |

2. **메인 창 저장 실패 시**: 화면에서 바꾼 상태를 되돌리지 않고 토스트로 알리기만 한다. 바뀐 값은 `mainContext`에 남아 다음 저장이 성공하면 함께 저장된다. 실패한 동작의 "완료함·삭제함 · 되돌리기" 토스트는 띄우지 않는다. (대안: 실패한 동작만 되돌리기 — 동작마다 되돌리는 코드가 필요해 범위가 커진다.)
3. **문구**: 메인 창 토스트 `"저장하지 못했습니다"`(되돌리기 버튼 없음, 5초). Quick Entry 안내 줄 `"저장하지 못했습니다 · ↩ 다시 시도 · esc 닫기"`(`Typography.caption`, `Theme.ink`). 빨간색은 그룹 색 전용이라 쓰지 않는다(설계 "색 사용 원칙").
4. **태그 정리 조회 실패 시**: 할 일 삭제는 그대로 하고, 쓰지 않는 태그 정리만 건너뛴다(빈 태그가 사이드바에 남을 수 있음). (대안: 삭제 자체를 중단 — 사용자는 삭제가 안 된 이유를 모른다.)
5. **목록 전환 시 선택**: 새 목록에 이전 선택이 보이면 유지, 없으면 해제(상세 패널은 "할 일을 선택하세요"). ⌘1~4, 사이드바 클릭, 그룹 새로 만들기 모두 같다.
6. **달력 ‹ › 와 커서 (계획 6 결정 변경)**: 계획 6은 "‹ ›는 달만 넘기고 커서는 그대로, 방향키를 누르면 커서의 달로 돌아온다"였다. 이를 **"‹ ›를 누르면 커서도 새 달의 같은 날로 옮긴다(그달에 없는 날이면 마지막 날, 예: 1/31 → 2/28)"**로 바꾼다. 그러면 커서가 늘 보이는 달에 있어 Return이 보이는 날만 고르고, 방향키도 보이는 달에서 이어진다. (대안: 커서는 두고, 커서가 보이는 달에 없을 때 Return을 무시 — 계획 6 결정은 지키지만, 화면에 커서 표시가 없는데 Return이 안 먹는 이유가 보이지 않는다.)

## Global Constraints

- 최소 macOS 26.0. `.xcodeproj`는 직접 수정하지 않는다(폴더 동기화라 파일만 만들면 된다).
- SwiftData 모델 속성을 바꾸지 않는다. `TodoItem.swift`는 건드리지 않는다. 바꿔야 하면 멈추고 묻는다(Leo 확인 1의 안 3은 별도 계획).
- 색·글자·간격은 `docs/design-tokens.md` 값만 쓴다. 강조색은 라벤더 `Theme.accent` 하나. 오류 표시에 빨강을 쓰지 않는다.
- 모션: `Motion.standard(reduceMotion:)`, 입력을 막지 않는다. 새 토스트는 기존 되돌리기 토스트와 같은 등장·사라짐.
- 코드 규칙: `Models/`·`Logic/`은 AppKit·UserNotifications를 import하지 않는다. 낯선 Swift 패턴(클로저 주입, `throws`, `NotificationCenter` 게시)에는 짧은 한국어 주석. 커밋 메시지는 한국어.
- 저장 실패 알림 이름: `Persistence.saveDidFail` (`Notification.Name("ToDoDoSaveDidFail")`). 시간대 키: `"lastTimeZoneID"`.
- 알림 식별자·한도는 계획 5 그대로: `"deadline-YYYY-MM-DD"`, 최대 60개.
- 테스트: 스위트는 `@MainActor`. 컨테이너는 지역 변수로 붙잡는다(`let container = try AppSchema.makeContainer(inMemory: true); let context = container.mainContext`). 날짜는 `ToDoDoTests/TestDates.swift`의 `testCalendar`(서울)·`day(_:_:_:hour:)`. 서머타임·시간대 테스트용으로 같은 파일에 `nyCalendar`(America/New_York 그레고리력)를 더한다.
- 실패 주입용 클로저: `struct TestSaveError: Error {}`를 `ToDoDoTests/TestDates.swift` 옆 새 파일 `ToDoDoTests/TestFailures.swift`에 두고, `let failingCommit: Persistence.Commit = { _ in throw TestSaveError() }`.
- 테스트 명령: `xcodebuild -scheme ToDoDo -destination 'platform=macOS' -derivedDataPath build/DerivedData test -only-testing:ToDoDoTests 2>&1 | grep -E "Test run with|TEST SUCCEEDED|TEST FAILED|error:" | tail -5`.

## Review Focus

1. **Quick Entry에서 실패 후 다시 ↩**: 할 일이 두 개 생기지 않는다(실패한 삽입과 그때 새로 만든 태그를 컨텍스트에서 뺀다). 작업 1 `실패하면_삽입을_되돌린다`.
2. **바뀐 게 없는 저장**(제목만 고침 등)에는 대기 알림을 하나도 지우거나 더하지 않는다. 작업 4 `같으면_아무것도_안함`.
3. ~~시간대를 옮긴 뒤~~ — 안 0으로 제외(작업 6 없음). 대신 **서머타임 전환일**에도 설정 시각(9:00)에 알린다. 작업 5 테스트.
4. **목록을 바꾼 직후에도 선택이 지켜져야 하는 경우**: Logbook에서 ⌘N(오늘로 옮기며 새 할 일 선택), ⌘K 검색 결과 열기(목적지 목록에 그 할 일이 있음)에서 선택이 풀리지 않는다. 작업 7 테스트.
5. **달 길이가 다른 달로 넘기기**: 1/31에서 › → 2/28(윤년 2028이면 2/29), 3/31에서 ‹ → 2/28. 작업 8 테스트.

---

### Task 1: Quick Entry 저장 실패 시 창 유지 (P1)

**Files:**
- Create: `ToDoDo/Logic/Persistence.swift`
- Create: `ToDoDoTests/TestFailures.swift`
- Modify: `ToDoDo/Logic/QuickEntryDraft.swift:20-40`
- Modify: `ToDoDo/Logic/TagEditing.swift:48-61` (`addTags`)
- Modify: `ToDoDo/Features/Detail/TagEditor.swift:49` (`addTags` 호출을 `try?`로 — 실패 표시는 작업 2가 `save()`로 처리)
- Modify: `ToDoDo/Features/QuickEntry/QuickEntryView.swift:122-126, 153-166`
- Test: `ToDoDoTests/QuickEntryDraftTests.swift`, `ToDoDoTests/TagEditingTests.swift`

**Interfaces:**
- Produces:
  ```swift
  enum Persistence {
      /// 저장 동작. 테스트에서 실패를 흉내 내려고 클로저로 바꿔 끼운다.
      typealias Commit = (ModelContext) throws -> Void
      static let commit: Commit = { try $0.save() }
      static let saveDidFail = Notification.Name("ToDoDoSaveDidFail")
      /// 저장하고 성공 여부를 돌려준다. 실패하면 saveDidFail을 게시한다(작업 2가 받는다).
      @discardableResult
      static func save(_ context: ModelContext, commit: Commit = Persistence.commit) -> Bool
  }
  // QuickEntryDraft — 제목이 비면 nil, 저장 실패면 throw(이때 이번에 넣은 할 일·새 태그는 컨텍스트에서 뺀 상태)
  func save(groups: [TodoGroup], calendar: Calendar, in context: ModelContext,
            commit: Persistence.Commit = Persistence.commit) throws -> TodoItem?
  // TagEditing — 기존 태그 조회가 실패하면 throw(중복 태그를 만들지 않음). 이번에 새로 만든 태그를 돌려준다.
  @discardableResult
  static func addTags(from input: String, to item: TodoItem, in context: ModelContext,
                      fetchTags: (ModelContext) throws -> [TodoTag] = { try $0.fetch(FetchDescriptor<TodoTag>()) }) throws -> [TodoTag]
  ```

- [ ] **Step 1: 실패하는 테스트 작성**
  - `ToDoDoTests/TestFailures.swift`: `struct TestSaveError: Error {}`, `let failingCommit: Persistence.Commit = { _ in throw TestSaveError() }`.
  - `QuickEntryDraftTests.실패하면_던진다`: 제목 "A", `commit: failingCommit` → `#expect(throws: TestSaveError.self) { try draft.save(..., commit: failingCommit) }`.
  - `QuickEntryDraftTests.실패하면_삽입을_되돌린다`: 기존 태그 "배포" 저장해 둠. 제목 "A", tagText "배포, 새태그"로 실패 저장 → `context.fetch(FetchDescriptor<TodoItem>())`가 비었고, `TodoTag` 이름은 `["배포"]`뿐(새태그 없음). 이어서 같은 draft를 기본 commit으로 저장 → `TodoItem` 정확히 1개, 태그 `["배포", "새태그"]`.
  - 기존 테스트의 `draft.save(...)` 호출은 `try`로 바꾼다(제목 빔 → `nil` 그대로).
  - `TagEditingTests.조회가_실패하면_태그를_만들지_않는다`: `fetchTags: { _ in throw TestSaveError() }` → throws, `item.tags`가 비고 `TodoTag` 0개.
  - `TagEditingTests.새로_만든_태그만_돌려준다`: 기존 "배포" + 입력 "배포, UI" → 반환 이름 `["UI"]`.
- [ ] **Step 2: 실패 확인** — 테스트 명령. Expected: `Persistence`·`commit:` 인자 없음으로 빌드 실패.
- [ ] **Step 3: 구현**
  - `Persistence.save`: `do { try commit(context); return true } catch { NotificationCenter.default.post(name: saveDidFail, object: nil); return false }`. `assertionFailure`는 쓰지 않는다(디버그 빌드에서 앱이 멈춰 오류 표시를 확인할 수 없으므로).
  - `TagEditing.addTags`: 처음에 `try fetchTags(context)`. 반환할 새 태그는 `existing`에 없던 것만.
  - `QuickEntryDraft.save`: `addTags`가 던지거나 `commit`이 던지면 `context.delete(item)`과 새로 만든 태그 `context.delete`를 한 뒤 다시 던진다. `context.rollback()`은 쓰지 않는다(메인 창과 같은 `mainContext`라 메인 창의 저장 전 편집까지 지운다).
  - `QuickEntryView`: `@State private var saveFailed = false`. `submit()` 안에서 `do { try draft.save(...); onClose() } catch { saveFailed = true; isSaving = false }`. `hint`는 `saveFailed`면 `"저장하지 못했습니다 · ↩ 다시 시도 · esc 닫기"`(`Typography.caption`, `Theme.ink`), 아니면 기존 문구. 입력값(`draft`)은 그대로 둔다.
  - `TagEditor.commit()`: `_ = try? TagEditing.addTags(...)` (조회 실패 시 아무 태그도 안 붙음).
- [ ] **Step 4: 통과 확인** — 테스트 명령. Expected: 전체 통과.
- [x] **Step 5: 프리뷰** — Xcode MCP로 `QuickEntryView`의 저장 실패 다크·라이트 프리뷰를 렌더링해 안내 문구가 한 줄에 들어가는 것을 확인했다.
- [ ] **Step 6: 커밋** — `git add ToDoDo/Logic/Persistence.swift ToDoDo/Logic/QuickEntryDraft.swift ToDoDo/Logic/TagEditing.swift ToDoDo/Features/Detail/TagEditor.swift ToDoDo/Features/QuickEntry/QuickEntryView.swift ToDoDoTests/TestFailures.swift ToDoDoTests/QuickEntryDraftTests.swift ToDoDoTests/TagEditingTests.swift && git commit -m "fix: Quick Entry 저장 실패 시 창을 닫지 않고 입력을 지킨다"`

막히는 점·새 실패 모드: 실패 후 Esc로 닫으면 입력은 버려진다(의도). 같은 `mainContext`의 자동 저장이 다른 동작 때문에 실패할 때도 Quick Entry가 실패를 받는다 — 그 경우에도 지금 입력만 빼므로 메인 창 편집은 남는다.

### Task 2: 메인 창 저장 실패 토스트 (P1)

**Files:**
- Modify: `ToDoDo/Features/Shell/AppState.swift` (`UndoToast`, `deleteGroup`, `makeNewItem`, `toggleComplete`, `delete`, `undo`, `save`)
- Modify: `ToDoDo/Logic/ItemDeletion.swift:45-61, 63-104`
- Modify: `ToDoDo/Features/Shell/RootView.swift` (`.onReceive(Persistence.saveDidFail)` 한 줄)
- Modify: `ToDoDo/Features/TaskList/UndoToastView.swift` (`onUndo`를 선택적으로)
- Modify: `ToDoDo/Features/TaskList/TaskListView.swift` (`undoToast`·`toastMessage`)
- Modify: 각자의 `save()` 본문만 `Persistence.save(modelContext)`로: `DetailView.swift:79-85`, `TagEditor.swift:61-67`, `SubtaskEditor.swift:123-129, 247-253`, `GroupRow.swift:167-173`, `SidebarView.swift:235-241`
- Test: `ToDoDoTests/AppStateTests.swift`, `ToDoDoTests/ItemDeletionTests.swift`

**Interfaces:**
- Consumes: 작업 1의 `Persistence.Commit`, `Persistence.commit`, `Persistence.save(_:commit:)`, `Persistence.saveDidFail`
- Produces:
  ```swift
  // AppState
  enum UndoToast: Equatable { case completed(itemID:stamp:), deleted(ItemSnapshot), saveFailed }
  var commit: Persistence.Commit = Persistence.commit   // 테스트가 바꿔 끼운다
  func showSaveFailure()   // undoToast = .saveFailed, undoToastSerial += 1
  // ItemDeletion — 저장이 실패하면 nil (이때도 컨텍스트에서는 지워진 상태)
  @discardableResult
  static func delete(_ item: TodoItem, in context: ModelContext,
                     commit: Persistence.Commit = Persistence.commit) -> ItemSnapshot?
  @discardableResult
  static func restore(_ snapshot: ItemSnapshot, groups: [TodoGroup], in context: ModelContext,
                      commit: Persistence.Commit = Persistence.commit) -> TodoItem
  // UndoToastView — onUndo가 nil이면 "되돌리기" 버튼을 그리지 않는다
  init(message: String, onUndo: (() -> Void)?)
  ```

- [ ] **Step 1: 실패하는 테스트 작성** (`state.commit = failingCommit`)
  - `AppStateTests.완료_저장이_실패하면_완료_알림을_띄우지_않는다`: 할 일 3개, 가운데 완료 → `state.undoToast != .completed(...)`(`nil`이거나 `.saveFailed`가 아님을 확인하려면 `if case .completed = state.undoToast { Issue.record() }`).
  - `AppStateTests.삭제_저장이_실패하면_삭제_알림을_띄우지_않는다`: 같은 식으로 `.deleted`가 아님.
  - `AppStateTests.저장_실패_알림은_번호를_늘린다`: `showSaveFailure()` 두 번 → `undoToast == .saveFailed`, `undoToastSerial` 2 증가.
  - `ItemDeletionTests.저장이_실패하면_nil`: `delete(item, in:, commit: failingCommit) == nil`.
  - `PersistenceTests`(새 파일 `ToDoDoTests/PersistenceTests.swift`) `.실패하면_false와_알림`: `NotificationCenter.default.addObserver(forName: Persistence.saveDidFail, ...)`로 받은 횟수 1, 반환 false. 성공 commit이면 true, 알림 0.
- [ ] **Step 2: 실패 확인** — 테스트 명령. Expected: `commit`·`saveFailed`·`showSaveFailure` 없음으로 빌드 실패.
- [ ] **Step 3: 구현**
  - `AppState.save(_:)`는 `Persistence.save(context, commit: commit)`를 돌려준다(`Bool`). `toggleComplete`·`delete`는 저장이 실패하면 되돌리기 토스트를 설정하지 않고 끝낸다(선택 이동은 그대로). 토스트는 `RootView`가 `Persistence.saveDidFail`을 받아 `appState.showSaveFailure()`로 띄운다 — `AppState`가 직접 띄우지 않아 두 번 뜨지 않는다.
  - `undo`의 `.saveFailed` 경우는 아무것도 하지 않는다.
  - `RootView`: `.onReceive(NotificationCenter.default.publisher(for: Persistence.saveDidFail).receive(on: RunLoop.main)) { _ in appState.showSaveFailure() }`.
  - `TaskListView.toastMessage`: `.saveFailed` → `"저장하지 못했습니다"`. `UndoToastView`에 넘기는 `onUndo`는 `.saveFailed`면 `nil`. 5초 뒤 닫힘·모션은 기존 그대로.
  - 위 "Modify" 목록의 다른 뷰들은 `private func save()` 본문을 `Persistence.save(modelContext)` 한 줄로 바꾼다(호출부는 그대로).
- [ ] **Step 4: 통과 확인** — 테스트 명령. Expected: 전체 통과.
- [x] **Step 5: 프리뷰** — Xcode MCP 다크·라이트 프리뷰에서 저장 실패 토스트의 높이가 기존 토스트와 같고 되돌리기 버튼이 표시되지 않는 것을 확인했다.
- [ ] **Step 6: 커밋** — `git commit -am "fix: 메인 창 저장 실패를 토스트로 알린다"` (새 테스트 파일은 `git add ToDoDoTests/PersistenceTests.swift` 먼저)

막히는 점·새 실패 모드: 같은 실패가 계속되면 동작할 때마다 토스트가 다시 뜬다(의도: 계속 실패 중임을 보여 줌). 제목·메모 입력은 자동 저장에 기대므로 이 경로로 잡히지 않는다(자동 저장 실패는 SwiftData가 알려 주지 않음 — 다음 명시적 저장에서 함께 실패하며 드러난다).

### Task 3: 할 일 삭제가 다른 할 일의 태그를 지우지 않게 (P2)

**Files:**
- Modify: `ToDoDo/Logic/ItemDeletion.swift:48-61, 80-84`
- Test: `ToDoDoTests/ItemDeletionTests.swift`

**Interfaces:**
- Consumes: 작업 2의 `ItemDeletion.delete(_:in:commit:)`, `restore(_:groups:in:commit:)`
- Produces:
  ```swift
  static func delete(_ item: TodoItem, in context: ModelContext,
                     commit: Persistence.Commit = Persistence.commit,
                     fetchItems: (ModelContext) throws -> [TodoItem] = { try $0.fetch(FetchDescriptor<TodoItem>()) }) -> ItemSnapshot?
  static func restore(_ snapshot: ItemSnapshot, groups: [TodoGroup], in context: ModelContext,
                      commit: Persistence.Commit = Persistence.commit,
                      fetchTags: (ModelContext) throws -> [TodoTag] = { try $0.fetch(FetchDescriptor<TodoTag>()) }) -> TodoItem
  ```

- [ ] **Step 1: 실패하는 테스트 작성**
  - `조회가_실패하면_태그_정리를_건너뛴다`: 할 일 A·B가 태그 "배포"를 같이 쓰고, A만 "UI"를 씀. `delete(A, in:, fetchItems: { _ in throw TestSaveError() })` → A는 지워짐, `TodoTag` 이름 `["UI", "배포"]` 둘 다 남음, `B.tags` 이름 `["배포"]`.
  - `조회가_성공하면_혼자_쓰던_태그만_지운다`(기존 동작 고정): 같은 준비, 기본 조회 → 태그 `["배포"]`만 남음.
  - `되살릴_때_태그_조회가_실패하면_태그를_만들지_않는다`: 스냅숏에 "배포"가 있고 저장소에 "배포" 태그가 이미 있음. `restore(..., fetchTags: 던짐)` → `TodoTag` "배포"는 여전히 1개.
- [ ] **Step 2: 실패 확인** — 테스트 명령. Expected: `fetchItems:` 인자 없음으로 빌드 실패.
- [ ] **Step 3: 구현** — `delete`: `guard let all = try? fetchItems(context)`가 실패하면 고아 태그 목록을 `[]`로 둔다(할 일 삭제·저장은 진행, Leo 확인 4). `restore`: 이름마다 `try? fetchTags(context)`가 실패하면 그 태그는 건너뛴다(중복 생성 방지, 되살린 할 일에서 그 태그만 빠짐).
- [ ] **Step 4: 통과 확인** — 테스트 명령. Expected: 전체 통과.
- [ ] **Step 5: 커밋** — `git commit -am "fix: 조회 실패 시 할 일 삭제가 다른 할 일의 태그를 지우지 않게"`

새 실패 모드: 조회 실패 때 지운 할 일만 쓰던 태그가 사이드바에 빈 채로 남는다(태그 목록에서 지울 수 있음).

### Task 4: 마감 알림을 바뀐 것만 갱신 (P2)

**Files:**
- Create: `ToDoDo/Logic/ReminderSync.swift`
- Modify: `ToDoDo/Features/Notifications/DeadlineNotifier.swift:64-101`
- Test: `ToDoDoTests/ReminderSyncTests.swift`

**Interfaces:**
- Consumes: `DeadlineReminder`, `DeadlineReminders.idPrefix`
- Produces:
  ```swift
  /// 이미 예약된 알림을 비교용 값으로 옮긴 것 (UserNotifications 타입을 Logic에 들이지 않으려고)
  struct ScheduledReminder: Equatable {
      let id: String
      let title: String
      let body: String
      let fire: DateComponents   // [.year, .month, .day, .hour, .minute]
  }
  enum ReminderSync {
      /// remove: 지울 id(접두어가 맞고 계획에 없는 것). add: 새로 넣거나 내용·시각이 바뀐 것.
      static func diff(planned: [DeadlineReminder], scheduled: [ScheduledReminder],
                       calendar: Calendar) -> (remove: [String], add: [DeadlineReminder])
  }
  ```

- [ ] **Step 1: 실패하는 테스트 작성** (`testCalendar`, 계획은 `DeadlineReminder`를 직접 만든다)
  - `같으면_아무것도_안함`: 계획 2개, 예약도 같은 2개 → remove `[]`, add `[]`.
  - `없어진_날은_지운다`: 예약에 `"deadline-2026-12-04"`, 계획에 없음 → remove `["deadline-2026-12-04"]`.
  - `새_날은_더한다`: 계획에만 12/5 → add에 12/5.
  - `본문이나_시각이_바뀌면_다시_더한다`: 같은 id, body "A" → "A, B" → add에 포함, remove에는 없음(같은 id로 `add`하면 시스템이 바꿔 끼운다). 시각 9:00 → 17:30도 같다.
  - `우리_알림이_아니면_건드리지_않는다`: 예약에 `"other-1"` → remove에 없음.
- [ ] **Step 2: 실패 확인** — 테스트 명령. Expected: `ReminderSync` 없음으로 빌드 실패.
- [ ] **Step 3: 구현**
  - `diff`: 계획의 `fire`는 `calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate)`로 만들어 비교.
  - `DeadlineNotifier.reschedule()`: 조회를 `do { items = try fetch } catch { return }`로 바꾼다 — **조회 실패면 기존 예약을 그대로 둔다**. 대기 요청 중 접두어가 맞는 것을 `ScheduledReminder`로 옮긴다(`trigger as? UNCalendarNotificationTrigger`의 `dateComponents`, 그 외는 `fire` 빈 값 → 다시 더해짐). `diff` 결과로 먼저 `removePendingNotificationRequests(withIdentifiers: remove)`, 그다음 `add`만 등록한다. 취소 확인(`Task.isCancelled`)은 지금처럼 지우기 전과 등록마다 둔다. 지우기 먼저인 이유: 지울 것은 어차피 계획에 없는 것이라 중간에 끊겨도 빠지는 알림이 없고, 64개 한도를 넘지 않는다.
- [ ] **Step 4: 통과 확인** — 테스트 명령. Expected: 전체 통과.
- [ ] **Step 5: 커밋** — `git add ToDoDo/Logic/ReminderSync.swift ToDoDoTests/ReminderSyncTests.swift ToDoDo/Features/Notifications/DeadlineNotifier.swift && git commit -m "fix: 마감 알림을 통째로 지우지 않고 바뀐 것만 갱신"`

막히는 점: `UNCalendarNotificationTrigger.dateComponents`가 넣은 성분 외에 `calendar`·`timeZone`을 채워 돌려줄 수 있다(추정). 비교 전에 다섯 성분만 남겨 새 `DateComponents`를 만든다. `DeadlineNotifier`는 단위 테스트가 없으므로 작업 9의 손 확인이 조회 실패 외 경로를 묶는다.

### Task 5: 서머타임 전환일에도 설정 시각에 알림 (P2)

**Files:**
- Modify: `ToDoDo/Logic/DeadlineReminders.swift:25, 38-41`
- Modify: `ToDoDoTests/TestDates.swift` (`nyCalendar` 추가)
- Test: `ToDoDoTests/DeadlineRemindersTests.swift`

**Interfaces:**
- Produces: 시그니처 변경 없음. `plan`과 `date(fromMinutes:on:calendar:)`의 계산만 "그날 0시 + n분"에서 "그날의 시·분"으로.
  `let nyCalendar: Calendar` (그레고리력, `America/New_York`)

- [ ] **Step 1: 실패하는 테스트 작성**
  - `봄_서머타임_시작일도_설정_시각`: `nyCalendar`, 마감 2027-03-14 0시(뉴욕), now 2027-03-13, minutes 540 → `fireDate`의 뉴욕 시·분 == (9, 0).
  - `가을_서머타임_끝나는날도_설정_시각`: 2027-11-07 → (9, 0).
  - `없는_시각은_다음_시각으로`: 2027-03-14, minutes 150(2:30, 이 날 뉴욕엔 없음) → 시·분이 (3, 30)이고 날짜가 3/14 (추정: `bySettingHour`의 기본 `.nextTime` 동작. 실제 값이 3:00이면 테스트 값을 실제에 맞추고 이유를 주석으로).
  - `분_변환_서머타임`: `date(fromMinutes: 540, on: 2027-03-14 15:00 NY, calendar: nyCalendar)`의 뉴욕 시·분 == (9, 0).
- [ ] **Step 2: 실패 확인** — 테스트 명령. Expected: 봄 10:00, 가을 8:00으로 실패(재현 스크립트와 같은 값).
- [ ] **Step 3: 구현** — 두 곳 모두 `calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: day)`(`day`는 `calendar.startOfDay(for:)`). `nil`이면 지금처럼 건너뜀/원래 값.
- [ ] **Step 4: 통과 확인** — 테스트 명령. Expected: 전체 통과(기존 서울 테스트 값 그대로).
- [ ] **Step 5: 커밋** — `git commit -am "fix: 서머타임 전환일에도 마감 알림을 설정 시각에"`

### Task 6: 시간대가 바뀌어도 날짜 유지 — 제외 (안 0)

**하지 않음 (Leo 확인 1 = 안 0, 2026-12-03).** 아래는 검토 기록으로 남긴다. 안 3은 계획 8에서 따로 한다.

**Files:**
- Create: `ToDoDo/Logic/DayRebase.swift`
- Modify: `ToDoDo/ToDoDoApp.swift` (`init`, 컨테이너를 만든 직후 한 번)
- Modify: `ToDoDo/Features/Shell/RootView.swift` (`.onReceive(.NSSystemTimeZoneDidChange)`)
- Modify: `ToDoDo/Features/Shell/AppState.swift:22-23` (시간대 변경 시 `calendar` 갱신)
- Test: `ToDoDoTests/DayRebaseTests.swift`

**Interfaces:**
- Consumes: 작업 1의 `Persistence.Commit`, `Persistence.commit`
- Produces:
  ```swift
  enum DayRebase {
      static let lastTimeZoneKey = "lastTimeZoneID"
      /// date가 old 시간대에서 가리키는 연·월·일의, new 시간대 0시
      static func rebase(_ date: Date, from old: TimeZone, to new: TimeZone) -> Date
      /// 모든 할 일의 whenDate·deadline을 옮기고 한 번 저장한다. 옮긴 할 일 수. 저장 실패면 throw.
      /// completedAt·createdAt은 실제 순간이라 옮기지 않는다.
      static func rebaseAll(in context: ModelContext, from old: TimeZone, to new: TimeZone,
                            commit: Persistence.Commit = Persistence.commit) throws -> Int
      /// UserDefaults의 마지막 시간대와 지금이 다르면 rebaseAll 후 키를 갱신. 처음이면 기록만.
      static func syncIfNeeded(in context: ModelContext, now zone: TimeZone = .current,
                               defaults: UserDefaults = .standard) 
  }
  // AppState
  func timeZoneDidChange(to calendar: Calendar)   // self.calendar 교체 + refreshToday()
  ```

- [ ] **Step 1: 실패하는 테스트 작성**
  - `서울에서_뉴욕으로_옮겨도_같은_날`: `rebase(서울 12/10 0시, from: Seoul, to: NY)`의 `nyCalendar` 연월일 == (2026, 12, 10), 시 == 0.
  - `되돌리면_원래_값`: 서울→뉴욕→서울 == 원래 `Date`.
  - `할_일_전부_옮기고_완료시각은_그대로`: 할 일 2개(하나는 when만, 하나는 deadline+completedAt) → `rebaseAll` 반환 2, 두 날짜는 뉴욕 연월일이 원래 서울 연월일과 같음, `completedAt` 불변.
  - `저장이_실패하면_던진다`: `rebaseAll(..., commit: failingCommit)`이 throws.
  - `처음에는_기록만`: 임시 `UserDefaults(suiteName:)`로 `syncIfNeeded(now: Seoul)` → 키 == "Asia/Seoul", 할 일 날짜 불변. 이어서 `syncIfNeeded(now: NY)` → 날짜가 뉴욕 같은 연월일 0시, 키 == "America/New_York".
- [ ] **Step 2: 실패 확인** — 테스트 명령. Expected: `DayRebase` 없음으로 빌드 실패.
- [ ] **Step 3: 구현**
  - `rebase`: old 시간대 그레고리력으로 `[.year, .month, .day]` → new 시간대 그레고리력 `date(from:)`.
  - `syncIfNeeded`: 키가 없으면 지금 ID를 쓰고 끝. 다르면 `rebaseAll` 성공 후에만 키 갱신(실패하면 다음 실행 때 다시).
  - `ToDoDoApp.init`: 컨테이너를 만든 뒤, 샘플 저장소가 아닐 때 `DayRebase.syncIfNeeded(in: container.mainContext)`.
  - `RootView`: `.onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange).receive(on: RunLoop.main))` → `NSTimeZone.resetSystemTimeZone()`, `DayRebase.syncIfNeeded(in: modelContext)`, `appState.timeZoneDidChange(to: Calendar.current)`. 저장되면 `DeadlineNotifier`가 `didSave`로 알림을 다시 짠다(별도 연결 불필요).
- [ ] **Step 4: 통과 확인** — 테스트 명령. Expected: 전체 통과.
- [ ] **Step 5: 커밋** — `git add ToDoDo/Logic/DayRebase.swift ToDoDoTests/DayRebaseTests.swift && git commit -am "fix: 시간대가 바뀌어도 할 일 날짜의 연·월·일을 유지"`

막히는 점·새 실패 모드: 앱이 켜진 채 시간대가 바뀌면 `Calendar.current`가 바로 새 시간대를 주는지 확실하지 않다(추정). 그래서 `resetSystemTimeZone()`을 먼저 부른다. Quick Entry 창은 열 때마다 `Calendar.current`를 새로 읽으므로 따로 손대지 않는다. 시간대 변경 직후 5초 안의 "삭제함" 되돌리기는 옛 날짜로 되살린다(드묾, 허용). 나중에 CloudKit 동기화를 켜면 이 방식은 기기끼리 서로 옮기기를 반복할 수 있으므로 그때 안 3으로 바꾼다.

### Task 7: 목록을 바꾸면 보이지 않는 선택을 해제 (P2)

선행: `feat/inline-title-edit`가 main에 병합된 뒤. 그 브랜치는 `RootView`의 `hasSelection`에 `!appState.isEditingListTitle`만 더했고 이 문제는 고치지 않는다. 이 작업은 `RootView`를 고치지 않으므로 그 줄과 충돌하지 않는다. 다른 목록으로 가면 편집 중이던 줄이 사라지며 그 브랜치의 `onDisappear`가 제목을 저장하고 `editingTitleItemID`를 비운다(그 브랜치 `TaskRowView`) — 여기서 따로 비울 필요 없다.

**Files:**
- Modify: `ToDoDo/Logic/KeyboardNavigation.swift`
- Modify: `ToDoDo/Features/TaskList/TaskListView.swift` (`body`의 바깥 `VStack`에 `.onChange` 하나)
- Test: `ToDoDoTests/KeyboardNavigationTests.swift`, `ToDoDoTests/AppStateTests.swift`

**Interfaces:**
- Produces:
  ```swift
  /// 목록이 바뀐 뒤의 선택: 새 목록에 보이면 그대로, 아니면 nil
  static func selectionAfterListChange(_ current: PersistentIdentifier?, in order: [PersistentIdentifier]) -> PersistentIdentifier?
  ```

- [ ] **Step 1: 실패하는 테스트 작성**
  - `KeyboardNavigationTests.목록에_있으면_유지`, `.없으면_해제`, `.선택이_없으면_nil`.
  - `AppStateTests.Logbook에서_새로_만들면_오늘_목록에_보인다`(회귀 방지): Logbook에서 `makeNewItem` → `TaskListSections.make(selection: state.sidebar, …)`의 `visibleOrder`에 `selectedItemID`가 들어 있다.
  - `AppStateTests.검색_결과의_할_일은_목적지_목록에_보인다`: 기존 `openSearchResult` 테스트 준비로 목적지 `visibleOrder`가 그 ID를 포함.
- [ ] **Step 2: 실패 확인** — 테스트 명령. Expected: `selectionAfterListChange` 없음으로 빌드 실패.
- [ ] **Step 3: 구현** — `TaskListView`에 `.onChange(of: appState.sidebar) { appState.selectedItemID = KeyboardNavigation.selectionAfterListChange(appState.selectedItemID, in: order) }`. `order`는 이 `body`에서 새 사이드바로 계산한 값이다. `AppState.sidebar`를 바꾸는 곳마다 고치지 않고 한 곳에서 처리한다.
- [ ] **Step 4: 통과 확인** — 테스트 명령. Expected: 전체 통과.
- [ ] **Step 5: 커밋** — `git commit -am "fix: 목록을 바꾸면 새 목록에 없는 선택을 해제"`

새 실패 모드: 목록을 바꾸는 순간 `@Query`가 아직 새 할 일을 못 받았다면 `order`에 없어 선택이 풀릴 수 있다(⌘N은 저장 후 선택하므로 해당 없음으로 추정. 작업 9 손 확인 4로 확인).

### Task 8: 달력 ‹ › 로 달을 넘기면 커서도 함께 (P3)

선행: `feat/plan6-calendar-appicon`(달력 시인성 작업 포함)이 main에 병합된 뒤. 그 전에는 `ToDoDo-calendar` worktree를 건드리지 않는다.

**Files:**
- Modify: `ToDoDo/Logic/MonthGrid.swift`
- Modify: `ToDoDo/Features/Detail/MonthCalendarView.swift` (`monthButton` 동작, 주석 "커서는 그대로 둔다")
- Modify: `docs/superpowers/plans/2026-12-03-plan6-calendar-appicon.md:116` 한 줄 — "계획 7에서 변경: ‹ ›는 커서도 새 달의 같은 날로 옮긴다"로 바꾼다(Leo 확인 6을 유지하면)
- Test: `ToDoDoTests/MonthGridTests.swift`

**Interfaces:**
- Produces:
  ```swift
  /// 커서를 n달 옮긴다. 같은 '일'로, 그달에 없으면 그달 마지막 날. 결과는 그날 0시.
  static func cursorMovingMonths(_ n: Int, from cursor: Date, calendar: Calendar) -> Date
  ```

- [ ] **Step 1: 실패하는 테스트 작성** (`MonthGrid.sundayFirst(testCalendar)`)
  - `달을_넘기면_같은_날`: 2026-12-15 +1 → 2027-01-15.
  - `없는_날은_마지막_날`: 2027-01-31 +1 → 2027-02-28. 2028-01-31 +1 → 2028-02-29. 2027-03-31 −1 → 2027-02-28.
  - `해를_넘긴다`: 2026-12-03 −12 → 2025-12-03.
- [ ] **Step 2: 실패 확인** — 테스트 명령. Expected: 함수 없음으로 빌드 실패.
- [ ] **Step 3: 구현** — `MonthGrid`: `calendar.date(byAdding: .month, value: n, to: startOfDay(cursor))`(Foundation이 월말을 그달 마지막 날로 맞춤 — 테스트로 확인). `MonthCalendarView.monthButton`: `cursor = MonthGrid.cursorMovingMonths(months, from: cursor, calendar: cal)`, `visibleMonth = MonthGrid.startOfMonth(cursor, calendar: cal)`. Return 처리는 그대로(커서가 늘 보이는 달에 있으므로).
- [ ] **Step 4: 통과 확인** — 테스트 명령. Expected: 전체 통과.
- [x] **Step 5: 프리뷰** — Xcode MCP로 `MonthCalendarView` 다크·라이트를 렌더링해 선택·오늘·커서 표시를 확인했다.
- [ ] **Step 6: 커밋** — `git commit -am "fix: 달력에서 달을 넘기면 커서도 그 달로 옮긴다"`

새 실패 모드: 고른 날이 있는 달에서 ›를 여러 번 눌렀다 ‹로 돌아와도 커서는 원래 날이 아니라 "같은 일자"에 있다(31일 → 2월 28일 → 3월 28일). 의도된 단순화.

### Task 9: 마무리 (컨트롤러)

- [x] **Step 1: 전체 테스트** — 2026-12-03 기준 `93eb374`에서 `xcodebuild test`로 테스트 188개(25개 스위트)가 통과했고, Xcode MCP 빌드도 오류 없이 성공했다.
- [ ] **Step 2: 손 확인** (Xcode로 실행, 실제 저장소)
  1. **Quick Entry**: 저장 실패는 일부러 만들 수 없으므로 DEBUG 전용 실행 인수는 두지 않는다. 프리뷰(작업 1 Step 5)로 문구를 보고, 정상 ↩ 저장 → 창 닫힘·목록에 1개 생김을 확인.
  2. **알림 동기화**: 알림 시각을 2분 뒤로 → 오늘 마감 할 일 2개 → 하나의 제목만 고침 → 그 시각에 알림이 1번 온다(본문에 새 제목). 하나를 완료 → 남은 하나만 알린다.
  3. ~~시간대~~ — 안 0이라 하지 않는다.
  4. **목록 전환**: 오늘에서 A 선택 → ⌘2 → 상세가 "할 일을 선택하세요"이고 ⌘P·⌘T가 비활성. A가 다가오는 일에도 보이는 경우(내일 할 일)엔 선택이 유지된다. Logbook에서 ⌘N → 오늘로 옮겨 새 할 일이 선택·제목 입력 상태. ⌘K로 다른 목록의 할 일을 열면 선택됨.
  5. **달력**: ⌘D → ›두 번 → 커서가 두 달 뒤 같은 일자에 보임 → Return → 그 날짜로 저장. 1/31에서 › → 2/28.
  6. **할 일 삭제**: 태그를 같이 쓰는 할 일 둘 중 하나를 ⌘⌫ → 다른 할 일의 태그가 남는다.
- [ ] **Step 3: 마무리** — 최종 전체 브랜치 검토. 병합은 Leo에게 묻고 한다. 푸시하지 않는다.

**입력 검증 (2026-12-03, `93eb374`)** — 별도 번들 ID의 Debug 앱과 샘플 저장소를 썼다. Quick Entry에서 Return으로 저장했을 때 창이 닫히고 제목이 한 건 저장됐다. `⌘4`로 Logbook을 연 뒤 `⌘N`으로 추가한 할 일은 오늘 날짜로 저장됐다. 이어서 `⌘D`, 오른쪽 화살표, Return으로 선택한 다음 날이 마감일로 저장됐다. 달의 화살표 버튼, 실제 알림 수신, 태그가 공유된 할 일의 삭제는 이 실행에서 확인하지 않았다.

## 예상 소요 (에이전트 실행 기준, 추정)

작업 1 약 1시간, 2 약 1.5시간, 3 30분, 4 1시간, 5 30분, 7 30분, 8 30분, 9 손 확인 30분(작업 6은 안 0으로 제외). 브랜치 4개를 병렬로 돌리면 가장 긴 save-failure(약 3시간)에 맞춰 끝난다.
