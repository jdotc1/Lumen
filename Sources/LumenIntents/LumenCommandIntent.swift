import AppIntents
import AppKit
import SwiftUI
import LumenUI

/// Include this package in the host app's `AppIntentsPackage.includedPackages`.
public struct LumenIntentsPackage: AppIntentsPackage {}

/// Failures are explicit: a saved shortcut never runs a removed or disabled command.
public enum LumenCommandIntentError: Error, LocalizedError, Equatable {
    case notConfigured
    case duplicateID(String)
    case unavailable(String)
    case disabled(String)
    case missingSymbol(String)

    public var errorDescription: String? {
        switch self {
        case .notConfigured: "The app has not configured its Lumen commands."
        case .duplicateID(let id): "More than one Lumen command has the identifier \(id)."
        case .unavailable(let id): "The command \(id) is no longer available."
        case .disabled(let id): "The command \(id) is currently disabled."
        case .missingSymbol(let name): "The command symbol \(name) could not be rendered."
        }
    }
}

/// One app-owned source of commands. Install during app initialization, before entity queries.
/// The provider is evaluated again at execution, so enabled state and actions cannot go stale.
@MainActor
public enum LumenIntentCommands {
    private static var provider: (@MainActor () -> [LumenCommand])?

    public static func configure(_ commands: @escaping @MainActor () -> [LumenCommand]) {
        provider = commands
    }

    /// All entries, including disabled ones; the menu, palette and intent share their identity. It
    /// throws for an id that two commands have and for a missing symbol, so a test of the app finds
    /// either one. In Shortcuts, only the commands concerned are affected.
    public static func entities() throws -> [LumenCommandEntity] {
        let commands = try commands()
        var seen: Set<String> = []
        for command in commands where !seen.insert(command.id).inserted {
            throw LumenCommandIntentError.duplicateID(command.id)
        }
        return try commands.map { try LumenCommandEntity(command: $0) }
    }

    /// Runs the command with this id. It fails when two commands have it, because either could be meant.
    public static func perform(id: String) throws {
        guard let command = try command(id) else { throw LumenCommandIntentError.unavailable(id) }
        guard command.isEnabled else { throw LumenCommandIntentError.disabled(id) }
        command.perform()
    }

    /// The commands people can choose in Shortcuts: those that can be told apart and shown.
    static func choices() throws -> [LumenCommandEntity] {
        let commands = try commands()
        let counts = Dictionary(commands.map { ($0.id, 1) }, uniquingKeysWith: +)
        return commands.filter { counts[$0.id] == 1 }.compactMap { try? LumenCommandEntity(command: $0) }
    }

    /// The command a saved Shortcut names, `nil` when the app no longer has it.
    static func entity(_ id: String) throws -> LumenCommandEntity? {
        try command(id).map { try LumenCommandEntity(command: $0) }
    }

    private static func command(_ id: String) throws -> LumenCommand? {
        let matches = try commands().filter { $0.id == id }
        guard matches.count < 2 else { throw LumenCommandIntentError.duplicateID(id) }
        return matches.first
    }

    private static func commands() throws -> [LumenCommand] {
        guard let provider else { throw LumenCommandIntentError.notConfigured }
        return provider()
    }
}

/// A metadata snapshot, never a captured action. Keep command IDs stable across app versions.
public struct LumenCommandEntity: AppEntity {
    public static var typeDisplayRepresentation: TypeDisplayRepresentation { "Lumen Command" }
    public static var defaultQuery: LumenCommandQuery { LumenCommandQuery() }

    public let id: String
    public let title: String
    /// The original Lumen glyph or SF Symbol name, unchanged from the command.
    public let systemImage: String
    private let image: DisplayRepresentation.Image

    @MainActor
    public init(command: LumenCommand) throws {
        id = command.id
        title = command.title
        systemImage = command.systemImage
        if systemImage.hasPrefix("lumen.") {
            guard LumenGlyph.named(systemImage) != nil,
                  let rendered = LumenIconTile.image(systemImage, hue: command.hue, size: 32, colorScheme: .light),
                  let tiff = rendered.tiffRepresentation,
                  let bitmap = NSBitmapImageRep(data: tiff),
                  let png = bitmap.representation(using: .png, properties: [:]) else {
                throw LumenCommandIntentError.missingSymbol(systemImage)
            }
            image = .init(data: png, isTemplate: false)
        } else {
            image = .init(systemName: systemImage)
        }
    }

    public var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(title)", image: image)
    }
}

public struct LumenCommandQuery: EntityStringQuery {
    public init() {}

    public func entities(for identifiers: [String]) async throws -> [LumenCommandEntity] {
        // A Shortcut asks for its one command, so it hears what is wrong with that one.
        if let id = identifiers.first, identifiers.count == 1 {
            return try await LumenIntentCommands.entity(id).map { [$0] } ?? []
        }
        let entities = try await LumenIntentCommands.choices()
        return identifiers.compactMap { id in entities.first { $0.id == id } }
    }

    public func entities(matching string: String) async throws -> [LumenCommandEntity] {
        try await LumenIntentCommands.choices().filter {
            string.isEmpty || $0.title.localizedStandardContains(string)
        }
    }

    public func suggestedEntities() async throws -> [LumenCommandEntity] {
        try await LumenIntentCommands.choices()
    }
}

/// One statically discoverable action with a dynamically queried command parameter.
/// The host supplies a literal `AppShortcutsProvider`; individual commands are entity choices,
/// not dynamically synthesized intent types or shortcut tiles.
public struct LumenCommandIntent: AppIntent {
    public static var title: LocalizedStringResource { "Run Lumen Command" }
    public static var supportedModes: IntentModes { .foreground }
    public static var parameterSummary: some ParameterSummary { Summary("Run \(\.$command)") }

    @Parameter(title: "Command") public var command: LumenCommandEntity

    public init() {}

    public init(command: LumenCommandEntity) {
        self.command = command
    }

    @MainActor
    public func perform() async throws -> some IntentResult {
        try LumenIntentCommands.perform(id: command.id)
        return .result()
    }
}
