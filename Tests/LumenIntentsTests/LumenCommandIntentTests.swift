import AppIntents
import XCTest
import LumenUI
@testable import LumenIntents

@MainActor
final class LumenCommandIntentTests: XCTestCase {
    @MainActor private final class CommandState {
        var calls = 0
        var enabled = true
        var increment = 1
    }

    func testEntityListPreservesIDsTitlesAndSymbols() async throws {
        let commands = [
            LumenCommand(id: "colors", "Show Colors", category: "View", systemImage: "paintpalette") {},
            LumenCommand(id: "inspector", "Toggle Inspector", category: "View", systemImage: "sidebar.trailing") {},
            LumenCommand(id: "palette", "Open Command Palette", category: "View", systemImage: "command") {},
        ]
        LumenIntentCommands.configure { commands }
        let entities = try await LumenCommandQuery().suggestedEntities()
        XCTAssertEqual(entities.map(\.id), commands.map(\.id))
        XCTAssertEqual(entities.map(\.title), commands.map(\.title))
        XCTAssertEqual(entities.map(\.systemImage), commands.map(\.systemImage))
        for entity in entities {
            XCTAssertEqual(String(localized: entity.displayRepresentation.title), entity.title)
            XCTAssertEqual(entity.displayRepresentation.image, .init(systemName: entity.systemImage))
        }
    }

    func testIntentPerformsTheSameActionAsTheCommand() async throws {
        var calls = 0
        let command = LumenCommand(id: "shared", "Shared Action", category: "View", systemImage: "command") { calls += 1 }
        LumenIntentCommands.configure { [command] }
        command.perform()
        let entity = try XCTUnwrap(LumenIntentCommands.entities().first)
        _ = try await LumenCommandIntent(command: entity).perform()
        XCTAssertEqual(calls, 2)
    }

    func testExecutionResolvesCurrentActionAndEnabledState() async throws {
        let state = CommandState()
        LumenIntentCommands.configure {
            let current = state.increment
            return [LumenCommand(id: "live", "Live Action", category: "View", systemImage: "command", isEnabled: state.enabled) {
                state.calls += current
            }]
        }
        let entity = try XCTUnwrap(LumenIntentCommands.entities().first)
        state.increment = 10
        _ = try await LumenCommandIntent(command: entity).perform()
        XCTAssertEqual(state.calls, 10)
        state.enabled = false
        XCTAssertThrowsError(try LumenIntentCommands.perform(id: entity.id)) {
            XCTAssertEqual($0 as? LumenCommandIntentError, .disabled("live"))
        }
        XCTAssertEqual(state.calls, 10)
    }

    func testRemovedAndDuplicateIDsFailExplicitly() throws {
        LumenIntentCommands.configure { [] }
        XCTAssertThrowsError(try LumenIntentCommands.perform(id: "gone")) {
            XCTAssertEqual($0 as? LumenCommandIntentError, .unavailable("gone"))
        }
        let command = LumenCommand(id: "same", "Duplicate", category: "View", systemImage: "command") {}
        LumenIntentCommands.configure { [command, command] }
        XCTAssertThrowsError(try LumenIntentCommands.entities()) {
            XCTAssertEqual($0 as? LumenCommandIntentError, .duplicateID("same"))
        }
    }

    /// Two commands with one id must not take the app's other commands out of Shortcuts.
    func testTwoCommandsWithOneIDAffectOnlyThatID() async throws {
        var ran: [String] = []
        func command(_ id: String, _ title: String, systemImage: String = "command") -> LumenCommand {
            LumenCommand(id: id, title, category: "View", systemImage: systemImage) { ran.append(title) }
        }
        LumenIntentCommands.configure {
            [command("open", "Open"), command("twice", "Reload Page"), command("twice", "Reload Folder"),
             command("glyph", "No Picture", systemImage: "lumen.unknown"), command("close", "Close")]
        }
        let query = LumenCommandQuery()
        let suggested = try await query.suggestedEntities().map(\.id)
        XCTAssertEqual(suggested, ["open", "close"])
        let found = try await query.entities(matching: "o").map(\.id)
        XCTAssertEqual(found, ["open", "close"])
        let several = try await query.entities(for: ["close", "twice", "open"]).map(\.id)
        XCTAssertEqual(several, ["close", "open"])
        _ = try LumenIntentCommands.perform(id: "close")
        XCTAssertEqual(ran, ["Close"])

        // A Shortcut that names the ambiguous one, or the one without a picture, hears why it fails.
        let failures: [(String, LumenCommandIntentError)] = [("twice", .duplicateID("twice")), ("glyph", .missingSymbol("lumen.unknown"))]
        for (id, expected) in failures {
            do {
                _ = try await query.entities(for: [id])
                XCTFail("\(id) was found")
            } catch { XCTAssertEqual(error as? LumenCommandIntentError, expected) }
        }
        XCTAssertThrowsError(try LumenIntentCommands.perform(id: "twice")) {
            XCTAssertEqual($0 as? LumenCommandIntentError, .duplicateID("twice"))
        }
        XCTAssertEqual(ran, ["Close"], "Neither of the two runs")
        let gone = try await query.entities(for: ["gone"])
        XCTAssertTrue(gone.isEmpty)
    }

    func testQueryRestoresIDsInRequestedOrderAndSearchesTitles() async throws {
        LumenIntentCommands.configure {
            ["Colors", "Inspector"].map { title in
                LumenCommand(id: title.lowercased(), title, category: "View", systemImage: "command") {}
            }
        }
        let query = LumenCommandQuery()
        let restored = try await query.entities(for: ["inspector", "missing", "colors"])
        XCTAssertEqual(restored.map(\.id), ["inspector", "colors"])
        let matches = try await query.entities(matching: "COLOR")
        XCTAssertEqual(matches.map(\.id), ["colors"])
    }

    func testLumenGlyphUsesRenderedImageAndUnknownGlyphFails() throws {
        let entity = try LumenCommandEntity(command:
            LumenCommand(id: "glyph", "Call Graph", category: "View", systemImage: "lumen.callGraph") {})
        XCTAssertEqual(entity.systemImage, "lumen.callGraph")
        XCTAssertNotNil(entity.displayRepresentation.image)
        XCTAssertNotEqual(entity.displayRepresentation.image, .init(systemName: "lumen.callGraph"))
        XCTAssertThrowsError(try LumenCommandEntity(command:
            LumenCommand(id: "missing", "Missing", category: "View", systemImage: "lumen.unknown") {})) {
            XCTAssertEqual($0 as? LumenCommandIntentError, .missingSymbol("lumen.unknown"))
        }
    }
}
