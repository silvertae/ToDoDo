import Foundation
import SwiftData
import Testing
@testable import ToDoDo

@MainActor
struct AutomationTaskTests {
    @Test func 허용하면_받은편지함에_저장한다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let input = #"{"title":"  회의 준비  ","notes":"자료 확인","deadline":"2026-12-10"}"#
        let id = try AutomationTask.create(input, allowed: true, in: context)
        let item = try #require(context.fetch(FetchDescriptor<TodoItem>()).first)
        #expect(item.persistentModelID == id)
        #expect(item.title == "회의 준비")
        #expect(item.notes == "자료 확인")
        #expect(item.group == nil)
        #expect(item.deadline.map { Calendar.current.component(.day, from: $0) } == 10)
    }

    @Test func 꺼져있거나_입력이_잘못되면_저장하지_않는다() throws {
        let container = try AppSchema.makeContainer(inMemory: true)
        let context = container.mainContext
        #expect(throws: AutomationTask.Failure.disabled) {
            try AutomationTask.create(#"{"title":"회의 준비"}"#, allowed: false, in: context)
        }
        #expect(throws: AutomationTask.Failure.invalidTitle) {
            try AutomationTask.create(#"{"title":"  "}"#, allowed: true, in: context)
        }
        #expect(throws: AutomationTask.Failure.invalidDeadline) {
            try AutomationTask.create(#"{"title":"회의 준비","deadline":"2026-02-30"}"#, allowed: true, in: context)
        }
        #expect(try context.fetchCount(FetchDescriptor<TodoItem>()) == 0)
    }
}
