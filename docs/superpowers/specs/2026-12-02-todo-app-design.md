# 나만의 ToDo앱 — 설계 문서 (Mac v1)

2026-12-02 · Leo

> 이 파일이 설계의 기준 문서다. 변경은 이 파일에서 한다.
> 원본 초안: https://claude.ai/artifact/TUNYhp9G3Y3KFdb5Vu9tbH

## 배경과 목적

회사 업무 관리용으로 쓰던 TickTick을 대체할 Mac 전용 할 일 앱을 SwiftUI로 직접 만든다. 꼭 필요한 기능만 넣고, 디자인과 조작감을 최우선으로 한다.

- **대체하려는 이유**: TickTick은 버그가 늘고, 쓰지 않는 기능이 계속 추가되고, 일부 기능이 유료로 묶였다. Things 3는 비싸고, 애플 미리알림은 기능이 부족하다.
- **사용 맥락**: 회사 PC(Mac)에서 고객사 유지보수, 인턴 교육 준비, 신규 고객사 프로토타입 개발 같은 업무를 그룹으로 나눠 관리한다.
- **성공 기준**: TickTick을 지우고 이 앱 하나로 매일 업무를 관리하게 되는 것. 앱이 즉시 열리고, 키보드만으로 대부분의 조작이 끝나며, 써도 무거워지지 않는다.

## 목표 · 비목표 · 반목표

**목표**

- 그룹 → 할 일 → 하위 할 일 구조로 업무를 정리하고, 오늘 할 일을 한눈에 본다.
- 언제 할지(When)와 마감(Deadline)을 나눠서 계획한다.
- 키보드만으로 입력, 이동, 완료, 속성 지정을 끝낸다.
- 정리해 둔 할 일과 메모를 검색으로 바로 찾는다.
- 디자인과 조작감이 매일 쓰고 싶을 만큼 좋다.

**비목표 (v1에서 하지 않음)**

- iPhone 앱, 기기 간 동기화 (이후 단계)
- 캘린더 뷰, 포모도로, 습관 트래커, 칸반
- 다른 사람과 공유·협업, TickTick 데이터 가져오기 (새로 시작하고 필요한 할 일만 직접 다시 입력)
- 반복 할 일 (논의되지 않음, 필요 시 다음 버전에서 검토)

**반목표 (기능은 돌아가도 실패로 보는 것)**

- 앱이 TickTick처럼 느려지거나, 실행·전환에서 기다림이 생기는 것
- 기능을 늘리다 화면이 복잡해지는 것
- 모션이 조작을 기다리게 만드는 것 (애니메이션이 끝나야 다음 키가 먹는 상태)

## 사용자와 업무 흐름

사용자는 한 명(Leo, 개발자)이고, 성격이 다른 업무 여러 개를 동시에 굴린다.

1. 업무 성격별로 **그룹**을 만든다. 예: 고객사 유지보수, 인턴 교육, 신규 프로토타입.
2. 그룹에 할 일을 추가하면서 언제 할지, 마감, 중요도, 상단 고정 여부, 태그를 정한다.
3. 할 일을 **하위 할 일**로 쪼개 하나씩 처리한다.
4. 아침에는 "오늘" 목록을 보고, 업무 중 떠오른 일은 Quick Entry로 바로 넣는다.
5. 끝낸 일은 Logbook으로 넘어가고, 지난 정보는 검색으로 찾는다.

## 기능 범위 (v1)

v1은 그룹·할 일·하위 할 일, 자동 목록 4개, 검색, Quick Entry, 키보드 조작, 마감 알림까지다. 표시 (제안)은 대화에서 확정되지 않아 이 문서가 정한 값이며, 검토 때 바꿀 수 있다.

### 데이터 구조

| 대상 | 속성 | 비고 |
| --- | --- | --- |
| 그룹 | 이름, 색상, 순서 | 한 단계만 (중첩 없음). 색상은 사용자가 팔레트에서 지정 |
| 할 일 | 제목, 메모, When(언제 할지), Deadline(마감), 중요도, 상단 고정, 태그, 소속 그룹, 완료 시각, 만든 시각 | 중요도는 없음·낮음·보통·높음 4단계 |
| 하위 할 일 | 제목, 완료 여부, 순서 | 한 단계만 |
| 태그 | 이름 | 할 일 하나에 여러 개 |

- When과 Deadline은 둘 다 비워 둘 수 있다. When은 날짜만, Deadline도 날짜만 갖는다 (제안: 시간 단위 마감은 v1에서 제외).
- 그룹 없이 만든 할 일은 "미분류"에 들어간다 (제안).

### 목록과 화면

- **오늘**: When이 오늘이거나 지난 미완료 할 일, 그리고 Deadline이 오늘이거나 지난 할 일 (제안).
- **다가오는 일**: When 또는 Deadline이 내일 이후인 할 일, 날짜순.
- **고정됨**: 상단 고정한 할 일 전체.
- **Logbook**: 완료한 할 일, 최근 완료순.
- **그룹별 / 태그별 목록**: 사이드바에서 선택.
- 할 일은 고정 → 마감 → 중요도 → 만든 순서로 자동 정렬하고, 손으로 순서를 바꾸지 않는다. 그룹(사이드바)과 하위 할 일만 드래그로 순서를 바꾼다. 목록의 할 일을 사이드바의 그룹 줄에 끌어 놓으면 그 그룹으로 옮긴다 (순서는 바뀌지 않음, Leo 요청 2026-12-03). 다가오는 일은 날짜별로 묶은 뒤 같은 날짜 안에서 같은 규칙을 따른다. 상단 고정은 그 할 일이 나오는 목록 안에서 맨 위에 둔다는 뜻이고, 고정만으로 오늘 목록에 들어가지는 않는다 (제안).
- 완료한 할 일은 목록에서 빠져 Logbook으로 간다. 완료 직후 몇 초간 되돌리기를 제공한다.
- **목록에서 제목 바로 고치기**: 이미 선택된 줄의 제목 글자를 한 번 더 누르면 그 자리에서 글자 칸이 된다(Finder 이름 바꾸기 방식, 선택 안 된 줄은 첫 클릭이 선택만). 선택된 줄의 제목 위에서만 I자 커서가 보인다. ↩ 또는 다른 곳을 누르면 저장, Esc는 원래 제목으로 되돌린다. 앞뒤 공백을 자르고 빈 제목은 저장하지 않는다. 고치는 동안 목록 단축키(Space·⌘⌫·↑↓·⌘T/⌘D/⌘P/⌘⇧M)와 줄 끌기는 꺼지고, ↩·Esc로 끝내면 목록 포커스로 돌아간다. 키보드·더블클릭으로 편집을 시작하지는 않는다 (Leo 요청 2026-12-03).

### 입력과 조작

- **Quick Entry**: 어떤 앱을 쓰고 있든 전역 단축키(기본 ⌃⌥Space, 설정에서 변경 가능)로 작은 입력창을 띄워 제목, 메모, When, 마감, 중요도, 그룹, 태그를 넣고 ↩로 저장한다. ⌃Space는 macOS 입력 소스 전환(한/영)과 겹치므로 기본값으로 쓰지 않는다 (제안).
- **키보드 중심 조작**: 아래 단축키는 시안에서 정한 초안이며, 시스템 단축키와 충돌하는지는 구현 때 확인한다.

| 동작 | 단축키 |
| --- | --- |
| 새 할 일 | ⌘N |
| 검색 | ⌘K (⌘F도 같은 검색창) |
| 위·아래 이동 | ↑ ↓ |
| 완료 | Space |
| 오늘로 보내기 (When = 오늘) | ⌘T |
| 마감 지정 | ⌘D |
| 상단 고정 | ⌘P |
| 그룹 이동 | ⌘⇧M |
| 라이트/다크 전환 | ⌘⇧L |
| 목록 전환 (오늘·다가오는 일·고정됨·Logbook) | ⌘1 ~ ⌘4 |
| Quick Entry (전역) | ⌃⌥Space (설정에서 변경) |

### 검색

- 제목, 메모, 하위 할 일, 태그를 함께 검색한다. 입력할 때마다 결과가 바로 바뀐다. ⌘K 창에서는 검색과 목록·그룹 이동만 하고, 할 일을 조작하는 명령은 v1에 넣지 않는다 (제안).
- 완료한 할 일(Logbook)도 검색 대상에 넣는다 (제안: 지난 정보를 찾아본다는 사용 방식에 맞춤).

### 알림

- macOS 알림으로 마감일 아침에 알린다 (제안: 알림 시각 기본값 오전 9시, 설정에서 변경).
- When 날짜 알림은 v1에서 넣지 않는다 (제안: 오늘 목록이 그 역할을 함).

## 화면 디자인

화면은 E 시안(`docs/mockups/E-Combined.html`, 이미지 `docs/mockups/E-dark.png`·`E-light.png`·`E-dark-group-color.png`, 캔버스: https://claude.ai/artifact/2vJ78BrQF6FL3ip5SJ7iQB#artboard-E-Combined)을 기준으로 한다. A 시안의 3단 구성에, 첨부한 디자인 시스템(Linear 스타일 분석 문서)에서 가져온 면 색 단계·얇은 테두리·라벤더 포인트 색을 입혔다. 색상·간격 값은 `docs/design-tokens.md`에 정리했다.

- **3단 구성**: 사이드바(검색, 자동 목록, 그룹, 태그, 테마 전환) · 목록(고정됨 / 오늘 할 일 구역) · 상세 패널(When, 마감, 중요도, 태그, 고정, 하위 할 일, 메모).
- **목록 한 줄**: 체크 원, 중요도 막대 아이콘, 제목, 둘째 줄에 그룹 색 점·그룹명·태그, 오른쪽에 하위 진행률(1/4)과 마감.
- **라이트/다크 모드**: 사이드바 하단 버튼과 ⌘⇧L로 전환한다. 다크는 거의 검은 바탕(#010102), 라이트는 흰 바탕에 연회색 면. 시스템 설정 따르기 옵션도 둔다 (제안).
- **그룹 색상**: 사용자가 그룹마다 8가지 팔레트(라벤더, 파랑, 청록, 초록, 노랑, 주황, 빨강, 보라)에서 고른다. 바꾼 색은 사이드바·목록·상세에 한꺼번에 반영된다.
- **색 사용 원칙**: 앱 자체의 강조색(버튼, 선택 테두리, 토글)은 라벤더(#5e6ad2) 하나만 쓴다. 그 외의 색은 그룹 색뿐이다. 마감 임박은 빨간색 대신 굵은 글씨로, 중요도는 막대 수로 표시한다.
- **글꼴**: 시스템 글꼴(SF Pro, 한글은 Apple SD Gothic Neo). 제목은 무게 600에 자간을 살짝 좁히고, 단축키·숫자는 고정폭 글꼴.
- **아직 정하지 않은 화면**: 다가오는 일, Logbook, 검색 결과, 설정, 그룹 추가·편집. E 시안의 스타일을 따라 구현 중에 만들고, 필요하면 시안을 추가한다.

## 모션과 조작감

모션은 자주 하는 조작에서는 최소한으로, 가끔 하는 조작에서는 더 풍부하게 쓴다. Apple HIG Motion이 자주 하는 조작에 모션을 피하고, 모션은 짧고 취소 가능해야 한다고 권하기 때문이다.

### 원칙

1. **기다리게 만들지 않는다**: 모든 모션은 0.2초 안팎이고, 애니메이션 도중에도 다음 키 입력을 바로 받는다.
2. **스프링이 기본**: 튀김 없는 `.smooth`, `.snappy`를 쓴다. 스프링은 움직이는 도중에 새 변화가 와도 끊김 없이 이어진다(WWDC23 "Animate with springs").
3. **출렁이는 모션 금지**: Goo, Jelly, Rubber 계열처럼 크게 튀는 모션은 쓰지 않는다.
4. **모션은 선택 사항**: macOS의 "동작 줄이기"가 켜져 있으면 이동·크기 변화를 페이드나 즉시 전환으로 바꾼다. 정보를 모션으로만 전달하지 않는다.
5. **트랙패드 햅틱**: 완료, 드래그 내려놓기 등 일부 순간에 가벼운 햅틱을 더한다 (제안).

### 적용 지점

| 순간 | 빈도 | 모션 | 참고한 예제 |
| --- | --- | --- | --- |
| 할 일 완료 | 매우 잦음 | 체크 표시만 짧게, 줄은 거의 느껴지지 않게 접힘 | Checkbox list |
| 완료·삭제 되돌리기 | 잦음 | 하단에 몇 초간 뜨는 되돌리기 | Undo button |
| 개수 변화 (오늘 5 → 4) | 잦음 | 숫자가 굴러가듯 바뀜 | Word roll |
| ⌘K 검색 | 보통 | 창이 살짝 튀어나오듯, 결과 재정렬 | Command palette |
| 그룹 색·날짜·중요도 선택 | 보통 | 누른 자리에서 팝오버가 자라나듯 | Spring dropdown, Morph popover |
| When/Deadline 선택 | 보통 | 두 날짜 사이 구간 강조 | Date range |
| 태그 입력 | 보통 | 입력한 태그가 칩으로 굳음 | Tag input |
| Quick Entry 열기 | 가끔 | 작은 창이 펼쳐지듯 | Expand card |
| 라이트/다크 전환, 고정 토글 | 가끔 | 선택 표시가 미끄러지듯 | Segmented control, Toggle switch |
| 사이드바 접기 | 가끔 | 부드럽게 접힘 | Sidebar collapse |

예제 이름은 https://designbookmark.com/motion 에서 참고했다. 해당 예제는 웹 코드라 그대로 쓰지 않고, SwiftUI의 스프링, `matchedGeometryEffect`, `PhaseAnimator`, SF Symbols 애니메이션으로 느낌만 다시 만든다.

## 기술 접근

SwiftUI로 만든 네이티브 Mac 앱이고, 데이터는 SwiftData로 Mac 안에만 저장한다. Mac과 iPhone을 모두 네이티브로 빠르게 만들 수 있고, 나중에 iCloud 동기화를 서버 없이 붙일 수 있기 때문이다.

### 검토한 대안

| 방식 | 장점 | 선택하지 않은 이유 |
| --- | --- | --- |
| **SwiftUI + SwiftData (선택)** | Mac·iPhone 코드 공유, 가장 빠름, 애플 기능(알림·단축키·위젯) 그대로 사용, 이후 iCloud 동기화 | — (Swift를 새로 익혀야 하는 부담은 Claude Code가 코드를 작성하고 설명하는 방식으로 덜어냄) |
| Electron | JS/TS와 웹 기술 사용 | iPhone 앱을 만들 수 없고, 무겁고 느려서 "빠른 앱" 목표와 충돌 |
| Tauri v2 | 웹 기술 + Rust, Mac 앱이 가벼움 | iOS 지원이 초기 단계이고 화면이 웹 느낌이라 네이티브 조작감 목표와 거리가 있음 |
| React Native (Expo) | 익숙한 JS/TS | Mac 지원이 iOS보다 약해 주로 쓰는 Mac 품질이 떨어짐 |
| Rust GUI (Dioxus, iced 등) | Rust 학습 | iOS 지원이 실험 단계이고 네이티브 느낌이 떨어짐, 학습 부담도 Swift보다 큼 |

### 구현 방침

- **데이터 저장**: SwiftData, 로컬 저장만. 나중에 iCloud(CloudKit) 동기화를 붙일 때 모델을 다시 만들지 않도록, 처음부터 CloudKit 제약에 맞춰 모델을 정의한다 (모든 속성은 선택적이거나 기본값 보유, 고유 제약 없음, 관계는 선택적).
- **100% 로컬**: 서버·로그인·계정·분석/오류 리포트 전송이 없다. 네트워크 없이 모든 기능이 동작한다. 데이터는 각 Mac의 앱 저장소(`~/Library/Containers/<번들 ID>/`)에만 있고, Mac마다 따로 쓴다 (Mac 간 공유 없음). 백업은 Time Machine에 맡긴다.
- **최소 지원 macOS**: 26.0. 그보다 새 API는 `if #available`로 감싼다.
- **Quick Entry**: 별도의 떠 있는 창(NSPanel)으로 만든다. 전역 단축키는 [KeyboardShortcuts](https://github.com/sindresorhus/KeyboardShortcuts)(sindresorhus, Swift Package)로 등록한다. 설정 화면의 단축키 입력 칸도 이 라이브러리가 제공한다. 샌드박스에서 동작하고 손쉬운 사용 권한이 필요 없다. v1의 외부 의존성은 이것 하나다.
- **알림**: 로컬 알림(UserNotifications)으로 마감 알림을 예약한다. 서버는 없다.
- **성능 목표 (제안)**: 앱 실행 후 1초 안에 입력 가능, 할 일 1,000개에서도 목록 전환·검색이 체감상 즉시.

### 앱 내부 구조

- 화면(View)이 `@Query`로 SwiftData를 직접 읽는다. 지금 선택된 목록·할 일 같은 화면 상태는 작은 `@Observable` 객체 하나에 둔다. 화면마다 ViewModel을 두는 MVVM이나 TCA는 `@Query`와 잘 맞지 않고 학습 부담이 커서 쓰지 않는다.
- 목록 조건(오늘·다가오는 일 등), 정렬(고정→마감→중요도→만든 순서), 검색 매칭, 알림 시각 계산 같은 규칙은 화면과 분리한 순수 함수로 두어 테스트한다.
- 폴더: `Models/`(SwiftData 모델) · `Logic/`(규칙) · `Features/`(Sidebar, TaskList, Detail, QuickEntry, Search, Settings) · `Design/`(디자인 토큰, 모션).
- `Models/`와 `Logic/`은 AppKit을 쓰지 않는다. 나중에 iPhone 앱이 그대로 가져다 쓰기 위해서다.

### 테스트 범위

- Swift Testing으로 `Logic/`의 규칙을 테스트한다: 정렬, 오늘·다가오는 일 필터(자정 경계, 지난 날짜), 검색 매칭, 알림 시각 계산.
- 메모리 전용 `ModelContainer`로 저장 → 조회를 확인한다.
- UI 자동 테스트는 v1에서 만들지 않는다 (템플릿의 UI 테스트 대상은 제거). 화면은 SwiftUI 프리뷰와 실제 사용으로 확인한다.
- 성능은 할 일 1,000개 샘플 데이터를 넣어 직접 확인한다 (필요하면 Instruments).

### 배포 (다른 Mac에 설치)

- App Store에 올리지 않는다. Xcode에서 Archive → "Copy App"으로 .app을 만들고, `hdiutil`로 .dmg에 담아 옮긴다. 빌드부터 .dmg 생성까지 스크립트 하나로 묶는다.
- Developer Program 미가입이라 Developer ID 서명·공증이 없으므로, 새 Mac에서 처음 열 때 시스템 설정 → 개인정보 보호 및 보안 → "그래도 열기"를 한 번 눌러야 한다.
- 나중에 Apple Developer Program(연 $99)에 가입하게 되면, 그때부터 Developer ID 서명·공증으로 경고 없는 .dmg를 만든다 (가입 여부는 이후 단계 1 참고).

## 개발 환경

코드는 터미널의 Claude Code가 쓰고, 빌드·프리뷰는 Xcode MCP로 확인하며, 실행·서명·조작감 확인은 Xcode 화면에서 한다.

| 구성 요소 | 역할 | 설치·연결 |
| --- | --- | --- |
| Claude Code (주 작업) | Swift 파일 작성·수정, 스킬 사용 | 기존 환경 |
| Xcode 내장 MCP (`xcrun mcpbridge`) | 빌드, 테스트, 이슈 확인, SwiftUI 프리뷰 렌더링, 파일을 프로젝트에 추가 | `claude mcp add --transport stdio xcode -- xcrun mcpbridge` (Xcode 26.3 이상) |
| Xcode 27 내장 스킬 (Apple 공식) | swiftui-specialist, swiftui-whats-new-27 등 최신 SwiftUI 가이드 | `xcrun agent skills export --output-dir ~/.claude/skills` |
| Sosumi MCP | Apple 문서, HIG, WWDC 영상 대본 조회 | https://sosumi.ai 안내에 따라 원격 MCP 등록 |
| 추가 스킬 1개 (선택) | SwiftUI Pro(Paul Hudson) 또는 SwiftUI Expert(Antoine van der Lee) 중 하나 | 설치 전 내용 검토, 둘 다 넣지 않음 |
| Xcode 화면 | 프로젝트 생성, 서명·Capabilities, 앱 실행, Instruments 성능 측정 | — |

- **프로젝트 생성 시 폴더 동기화 방식**(폴더에 넣은 파일이 자동으로 프로젝트에 포함)을 쓴다. AI가 .xcodeproj 파일을 직접 고치다 깨뜨리는 일을 막기 위해서다.
- 모든 도구는 Leo님 Mac의 Xcode 버전에 따라 달라지므로, 설치 단계에서 버전을 확인한 뒤 진행한다.
- 코드는 git으로 관리한다 (제안).

## 제약과 이후 단계

**제약**

- Mac 전용(macOS 26.0 이상), 사용자 한 명, 로컬 저장만. 로그인·서버 없음.
- Apple Developer Program 미가입 상태로 시작한다. 따라서 v1에는 iCloud 기능을 쓰지 않는다. 가입 여부는 동기화·iPhone 방식을 정할 때 함께 정한다.
- Leo님은 JS/Node 개발자이고 Swift는 처음이다. 코드는 읽고 이해할 수 있게 단순하게 쓰고, 낯선 패턴에는 설명을 단다.

**이후 단계**

1. **동기화와 iPhone 지원 (방식 미정, v1을 써 본 뒤 결정)**: 연 $99(Developer Program)가 필요한지는 동기화 방식이 아니라 **네이티브 iPhone 앱 여부**로 정해진다. 무료 계정으로 설치한 iPhone 앱은 7일마다 만료되고(기기당 3개 제한, 푸시 불가) 매일 쓰기 어렵기 때문이다. 후보:

   | 구성 | 연 비용 | 특징 |
   | --- | --- | --- |
   | 네이티브 iPhone 앱 + CloudKit | $99 | SwiftData에 CloudKit을 켜면 동기화 코드가 거의 없음. Apple 기기 전용 |
   | 네이티브 iPhone 앱 + 자체 서버(Cloudflare Workers + D1 등) | $99 + 서버 $0 | 동기화(오프라인 변경, 충돌, 삭제 전파)를 직접 구현. 웹·다른 OS로 확장 가능 |
   | Mac 앱 + 자체 서버(Cloudflare) + iPhone은 웹앱(PWA) | $0 | iPhone 화면을 JS로 만듦. 조작감은 네이티브보다 떨어지고 동기화는 직접 구현 |

   어느 쪽이든 공통으로 주의할 점:
   - 켜는 순간 각 Mac의 기존 데이터가 하나로 합쳐진다. 따로 쓰던 Mac이 여러 대면 합칠지 먼저 정한다.
   - 회사 업무 데이터가 개인 iCloud나 개인 서버로 나간다. 회사 정책을 먼저 확인한다.
   - CloudKit을 고르면: Capability(iCloud·원격 알림) 추가 → `ModelConfiguration`에 CloudKit 지정 → iPhone 대상 추가 후 `Models/`·`Logic/` 공유. 스키마를 운영에 배포한 뒤에는 필드 추가만 가능하다.
   - 자체 서버를 고르면: 동기화에 필요한 필드(`id`, 수정 시각, 삭제 표시)는 SwiftData 자동 마이그레이션으로 그때 추가한다. v1에서 미리 넣지 않는다.
   - 참고: Things 3는 로컬 DB + 자체 서버(Things Cloud) 구조다.
2. **iPhone 화면**: 보기·검색·간단한 메모 입력에 집중한다. 네이티브라면 밀어서 완료·삭제(Swipe deck), 당겨서 새로고침 같은 터치 모션을 검토한다.
3. **v1에서 빠진 기능 재검토**: 반복 할 일, 위젯, 메뉴바 등은 실제로 써 보고 필요할 때만 더한다.

## 결정 기록과 빌더 재량

### 결정 기록

| 결정 | 주체 |
| --- | --- |
| 네이티브 앱, SwiftUI로 개발 (Electron·Rust도 검토 후 제외) | Leo |
| v1은 Mac 전용, 동기화는 나중에 | Leo |
| 그룹 한 단계, 하위 할 일 한 단계 | Leo |
| When(언제 할지)과 Deadline(마감) 분리 | Leo |
| 검색 필수, Quick Entry 전역 단축키, Logbook, 키보드 중심 조작 | Leo |
| 디자인과 조작감 최우선, 꼭 필요한 기능만 | Leo |
| E 시안(A 레이아웃 + D 스타일) 기준, 라이트/다크 전환, 그룹 색상 지정 | Leo |
| Claude Code + Xcode MCP + Xcode 화면 구성으로 개발, TickTick 데이터는 가져오지 않고 새로 시작 | Leo |
| 자주 하는 조작의 모션 최소화 (HIG 근거) | Claude 제안 |
| ⌃⌥Space Quick Entry(설정 변경 가능), 고정→마감→중요도 자동 정렬(할 일은 수동 정렬 없음), ⌘K는 검색만, 중요도 4단계 | Claude 제안 |
| 본문에 (제안)으로 표시한 항목들 | Claude 제안 |
| 100% 로컬, Mac마다 데이터 따로 사용, 최소 macOS 26.0 | Leo |
| 동기화 방식(CloudKit / 자체 서버 / 웹앱)은 v1 사용 후 결정, v1에 동기화 대비 필드를 미리 넣지 않음 | Leo (2026-12-02) |
| 전역 단축키는 KeyboardShortcuts, `@Query` + 규칙 분리 구조, 규칙·데이터 위주 테스트(UI 자동 테스트 없음), 무료 .dmg 배포 | Claude 제안, Leo 승인 (2026-12-02) |

### 빌더 재량으로 남긴 것

- 뷰 분할 세부와 파일 이름 (위 폴더 구조 안에서)
- 스프링 세부 수치(0.2초 안팎 범위 안에서)
- 다가오는 일·Logbook·검색 결과·설정 화면의 세부 배치 (E 시안 스타일 안에서)

### 참고 자료

- Apple HIG — Motion: https://developer.apple.com/design/human-interface-guidelines/motion
- WWDC23 — Animate with springs: https://developer.apple.com/videos/play/wwdc2023/10158/
- WWDC23 — Wind your way through advanced animations: https://developer.apple.com/videos/play/wwdc2023/10157/
- designbookmark.com/motion: https://designbookmark.com/motion
- Xcode MCP 설정 가이드 (MartianCraft): https://martiancraft.com/blog/2026/11/xcode-mcp-server-setup-guide/
- Xcode 27 에이전트 스킬 (SwiftLee): https://www.avanderlee.com/ai-development/using-xcode-27s-agent-skills-in-claude-codex-and-cursor/
- SwiftUI Pro 스킬 (Paul Hudson): https://github.com/twostraws/SwiftUI-Agent-Skill
- SwiftUI Expert 스킬 (Antoine van der Lee): https://github.com/AvdLee/SwiftUI-Agent-Skill
- Mac 화면 시안 캔버스: https://claude.ai/artifact/2vJ78BrQF6FL3ip5SJ7iQB
