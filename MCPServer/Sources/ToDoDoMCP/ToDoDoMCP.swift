import Foundation
import MCP

@main
enum ToDoDoMCP {
    static func main() async throws {
        let shortcut = ProcessInfo.processInfo.environment["TODODO_SHORTCUT"] ?? "ToDoDo MCP"
        let server = Server(name: "ToDoDo", version: "1.0.0", capabilities: .init(tools: .init()))
        await server.withMethodHandler(ListTools.self) { _ in
            .init(tools: [
                Tool(
                    name: "create_task",
                    description: "Create a task in the ToDoDo inbox on this Mac.",
                    inputSchema: .object([
                        "type": "object",
                        "properties": .object([
                            "title": .object(["type": "string", "minLength": 1]),
                            "notes": .object(["type": "string"]),
                            "deadline": .object(["type": "string", "format": "date"]),
                        ]),
                        "required": .array(["title"]),
                        "additionalProperties": false,
                    ])
                ),
            ])
        }
        await server.withMethodHandler(CallTool.self) { request in
            guard request.name == "create_task",
                  let arguments = request.arguments,
                  let title = arguments["title"]?.stringValue,
                  !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  arguments.allSatisfy({ ["title", "notes", "deadline"].contains($0.key) && $0.value.stringValue != nil })
            else {
                return result("Expected create_task with a title and optional notes and deadline strings.", error: true)
            }
            do {
                let payload = try JSONEncoder().encode(arguments)
                let id = try await Task.detached {
                    try ShortcutBridge.createTask(payload, shortcut: shortcut)
                }.value
                return result("Created ToDoDo task with ID \(id).")
            } catch {
                return result(error.localizedDescription, error: true)
            }
        }
        try await server.start(transport: StdioTransport())
        await server.waitUntilCompleted()
    }

    private static func result(_ text: String, error: Bool = false) -> CallTool.Result {
        .init(content: [.text(text: text, annotations: nil, _meta: nil)], isError: error)
    }
}
