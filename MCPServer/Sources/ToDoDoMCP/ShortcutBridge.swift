import Foundation

enum ShortcutBridge {
    enum Failure: LocalizedError {
        case shortcutFailed, timedOut, missingTaskID

        var errorDescription: String? {
            switch self {
            case .shortcutFailed:
                "The shortcut failed. Check that it exists and that ToDoDo allows external task creation."
            case .timedOut:
                "The shortcut did not confirm a save in time. Check the ToDoDo inbox before retrying."
            case .missingTaskID:
                "The shortcut did not return a task ID. Check the ToDoDo inbox before retrying."
            }
        }
    }

    static func createTask(_ payload: Data, shortcut: String) throws -> String {
        let files = FileManager.default
        let folder = files.temporaryDirectory.appending(path: "tododo-mcp-\(UUID())")
        try files.createDirectory(at: folder, withIntermediateDirectories: false,
                                  attributes: [.posixPermissions: 0o700])
        defer { try? files.removeItem(at: folder) }

        let input = folder.appending(path: "task.txt")
        let output = folder.appending(path: "result.txt")
        try payload.write(to: input)
        let process = Process()
        process.executableURL = URL(filePath: "/usr/bin/shortcuts")
        process.arguments = [
            "run", "--input-path", input.path, "--output-path", output.path,
            "--output-type", "public.utf8-plain-text", "--", shortcut,
        ]
        // MCP stdout에는 프로토콜 메시지만 기록한다.
        process.standardOutput = FileHandle.nullDevice
        let finished = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in finished.signal() }
        try process.run()
        if finished.wait(timeout: .now() + .seconds(30)) == .timedOut {
            process.terminate()
            throw Failure.timedOut
        }
        guard process.terminationStatus == 0 else { throw Failure.shortcutFailed }

        let prefix = "tododo-task:"
        guard let text = try? String(contentsOf: output, encoding: .utf8)
            .trimmingCharacters(in: .whitespacesAndNewlines),
              text.hasPrefix(prefix)
        else { throw Failure.missingTaskID }
        let id = String(text.dropFirst(prefix.count))
        guard let decoded = Data(base64Encoded: id), !decoded.isEmpty else {
            throw Failure.missingTaskID
        }
        return id
    }
}
