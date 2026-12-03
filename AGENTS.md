# Repository Guidelines

## 프로젝트 구조

ToDoDo는 SwiftUI와 SwiftData를 사용하는 macOS 26 이상용 할 일 앱이다. 사용자 데이터는 기기에 저장한다.

- `ToDoDo/Features/`는 화면과 앱 상태를 기능별로 관리한다. 정렬, 검색, 알림 계획, 저장 로직은 `ToDoDo/Logic/`에 둔다.
- `ToDoDo/Models/`에는 SwiftData 모델과 마이그레이션이 있다. `ToDoDo/Design/`에는 글꼴, 간격, 색상, 모션에 쓰는 디자인 토큰이 있다.
- `ToDoDoTests/`에는 테스트를, `ToDoDo/Assets.xcassets/`와 `ToDoDo/AppIcon.icon/`에는 앱 리소스를 둔다. 설계 명세는 `docs/superpowers/specs/`, 화면 시안은 `docs/mockups/`에서 확인한다.

## 빌드, 실행, 배포

저장소 루트에서 다음 명령을 실행한다.

- `xcodebuild -scheme ToDoDo -destination 'platform=macOS' build`로 기본 빌드를 확인한다.
- `xcodebuild -scheme ToDoDo -destination 'platform=macOS' test`로 전체 테스트를 실행한다.
- 로컬에서 앱을 실행하려면 Xcode에서 `ToDoDo.xcodeproj`를 열고 `ToDoDo` 스킴과 `My Mac`을 선택한 뒤 `⌘R`을 누른다.
- `./scripts/make-dmg.sh`는 Release 빌드를 아카이브하고 `dist/ToDoDo-<버전>.dmg`를 만든다.

## 코드 스타일과 프로젝트 설정

들여쓰기는 공백 4칸을 쓴다. 타입은 `UpperCamelCase`, 함수와 속성은 `lowerCamelCase`로 쓴다. 낯선 Swift 패턴에는 짧은 한국어 주석을 단다. 화면을 수정할 때는 `docs/design-tokens.md`를 따르고, 빌드 후 SwiftUI 프리뷰에서 확인한다.

새 파일은 폴더 동기화로 포함되므로 해당 소스나 테스트 폴더에 추가한다. `.xcodeproj` 내부 파일은 직접 편집하지 않는다. SwiftData 속성은 선택적이거나 기본값이 있어야 하며, 관계는 선택적으로 선언한다. 모델에 `@Attribute(.unique)`를 사용하지 않는다.

## 테스트 작성

Swift Testing의 `@Test`와 `#expect`를 사용한다. 파일과 테스트 타입은 `ReminderSyncTests`처럼 `*Tests`로 끝낸다. 테스트 함수는 `같으면_아무것도_안함`처럼 동작을 한국어로 설명한다. 저장 테스트에는 인메모리 SwiftData 컨테이너를, 날짜 테스트에는 `TestDates.swift`의 도우미를 활용한다. 특정 테스트 타입만 실행하려면 테스트 명령에 `-only-testing:ToDoDoTests/ReminderSyncTests`를 추가한다.

## 커밋과 풀 리퀘스트

커밋은 `feat:`, `fix:`, `refactor:`, `docs:` 등의 접두사 뒤에 짧은 한국어 제목을 쓴다. 예를 들어 `fix: 목록을 바꾸면 새 목록에 없는 선택을 해제`처럼 변경 동작을 적는다. 마일스톤을 마치면 빌드가 통과하는지 확인하고 커밋한다. PR에는 변경 이유와 검증 결과를 적고, 관련 이슈가 있으면 연결한다. 화면이 바뀌면 확인할 수 있는 스크린샷을 첨부한다.
