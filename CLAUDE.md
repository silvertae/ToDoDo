# 나만의 ToDo앱 (Mac v1)

TickTick을 대체하는 개인용 Mac 할 일 앱. SwiftUI + SwiftData, 로컬 저장만.

## 먼저 읽을 것

- 설계 문서 (기준): `docs/superpowers/specs/2026-12-02-todo-app-design.md`
- 디자인 토큰: `docs/design-tokens.md`
- 기준 화면 시안: `docs/mockups/E-dark.png`, `E-light.png`, `E-dark-group-color.png` (이미지), `docs/mockups/E-Combined.html` (브라우저로 여는 클릭 가능한 시안, 색상·간격 값의 원본)
- 구현 계획이 생기면: `docs/superpowers/plans/`

## 작업 규칙

- 사용자는 JS/Node 개발자이고 Swift는 처음이다. 코드는 단순하게, 낯선 Swift/SwiftUI 패턴에는 짧은 한국어 주석을 단다.
- 설계 문서에 없는 기능은 추가하지 않는다. 필요해 보이면 먼저 묻는다.
- `.xcodeproj`(project.pbxproj)는 직접 수정하지 않는다. 프로젝트는 폴더 동기화 방식이므로 파일만 만들면 된다. 파일 추가가 필요하면 Xcode MCP를 쓴다.
- SwiftData 모델은 CloudKit 제약에 맞춘다: 모든 속성은 선택적이거나 기본값 보유, `@Attribute(.unique)` 금지, 관계는 선택적.
- 색상·글자·간격은 `docs/design-tokens.md`의 값만 쓴다. 강조색은 라벤더(#5E6AD2) 하나뿐이다.
- 모션: 튀김 없는 스프링(`.snappy`/`.smooth`), 0.2초 안팎, 애니메이션 중에도 입력을 막지 않는다. `accessibilityReduceMotion`을 존중한다.
- 화면을 바꾸면 Xcode MCP로 빌드하고 SwiftUI 프리뷰를 렌더링해 확인한다.
- 마일스톤 하나가 끝날 때마다 빌드 통과를 확인하고 커밋한다.
- 대화와 커밋 메시지는 한국어로 쓴다.
