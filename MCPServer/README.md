# ToDoDo 로컬 MCP 서버

`create_task`는 같은 Mac의 ToDoDo 받은 편지함에 할 일을 추가합니다. 제목(`title`)은 필수이고 메모(`notes`)와 마감일(`deadline`, `YYYY-MM-DD`)은 선택입니다. 마감일은 Mac의 시간대에서 날짜로 해석합니다.

## 최초 설정

1. 이 브랜치에서 빌드한 ToDoDo를 실행합니다. ToDoDo의 **설정 → 자동화**에서 **외부 할 일 추가 허용**을 켭니다. 앱을 실행한 상태에서 연결하세요.
2. macOS **단축어** 앱에서 `ToDoDo MCP`라는 단축어를 만듭니다. **ToDoDo → 외부 할 일 추가** 동작을 넣고 **할 일 JSON**에 **단축어 입력**을 지정합니다. 입력이 표시되지 않으면 매개변수를 보조 클릭해 **변수 삽입 → 단축어 입력**을 선택합니다. 허용하는 입력 유형은 **텍스트**로 지정합니다.
3. **중단 및 출력**(Stop and Output) 동작을 추가해 **외부 할 일 추가**의 결과를 출력합니다. 단축어 이름을 바꾼 경우 MCP 서버 환경변수 `TODODO_SHORTCUT`에 이름 또는 ID를 지정합니다.
4. 저장소 루트에서 서버를 빌드합니다. Xcode 26 이상의 Swift 6.2 이상이 필요합니다.

```sh
swift build --package-path MCPServer -c release
swift build --package-path MCPServer -c release --show-bin-path
```

두 번째 명령이 표시한 디렉터리의 `tododo-mcp` 절대 경로를 MCP 클라이언트에 **stdio** 서버 명령으로 등록합니다. 예를 들어 `mcpServers` JSON을 사용하는 클라이언트에서는 다음과 같이 설정합니다.

```json
{
  "mcpServers": {
    "tododo": {
      "command": "/absolute/path/to/tododo-mcp"
    }
  }
}
```

도구를 연결한 뒤 에이전트에게 “ToDoDo에 ‘회의 자료 준비’를 12월 10일 마감으로 추가해줘”처럼 요청합니다. 처음 실행할 때 macOS가 단축어 사용 권한을 요청할 수 있습니다. 저장에 성공하면 도구가 앱의 할 일 ID를 반환합니다. 결과가 시간 초과로 끝났다면 재시도 전에 받은 편지함을 확인하세요.

ToDoDo의 **외부 할 일 추가 허용**을 끄면 단축어를 통한 생성 요청도 거부됩니다.
