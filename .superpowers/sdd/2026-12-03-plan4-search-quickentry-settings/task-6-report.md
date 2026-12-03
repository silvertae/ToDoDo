# Task 6 Step 1 보고
- ShortcutHintBar.swift: hints를 계산 속성으로 바꿔 순서 Space, ⌘T, ⌘D, ⌘P, Quick Entry(설정값), ⌘⇧L, ⌘K 로 구성. 단축키가 없으면 Quick Entry 안내 생략. 낡은 주석 갱신.
- API: KeyboardShortcuts.getShortcut(for:)?.description 사용 (컴파일 통과).
- 명령: xcodebuild ... test -only-testing:ToDoDoTests -> 116 tests in 18 suites passed, TEST SUCCEEDED
