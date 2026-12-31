import Foundation
import LumenTokens

/// The theme files a command works with, each read once, and the parents they may inherit from: the files named
/// with `--parent` and, for `validate`, the ones it checks. A built-in theme's id always means that theme.
final class ThemeFiles {
    private let registry: LumenRegistry
    private var read: [URL: Result<LumenTheme, any Error>] = [:]
    private var offered: [URL: String?] = [:]
    private var parents: [String: [(file: String, theme: LumenTheme)]] = [:]
    private var unreadable: [String] = []

    /// - Parameter parents: the files named with `--parent`; one that can't be a parent is an error.
    init(registry: LumenRegistry, parents: [String] = []) throws {
        self.registry = registry
        for path in parents {
            if let reason = offer(path) { throw ReportError("\(Self.name(path)): \(reason)") }
        }
    }

    static func name(_ path: String) -> String { URL(fileURLWithPath: path).lastPathComponent }

    private static func key(_ path: String) -> URL { URL(fileURLWithPath: path).resolvingSymlinksInPath().standardizedFileURL }

    func theme(at path: String) throws -> LumenTheme {
        let key = Self.key(path)
        let result = read[key] ?? Result { try Self.read(path) }
        read[key] = result
        return try result.get()
    }

    private static func read(_ path: String) throws -> LumenTheme {
        // The version alone first: a newer format may change the shape of every other field.
        struct Header: Decodable { let schemaVersion: Int? }
        let data = try Data(contentsOf: URL(fileURLWithPath: path))
        if let version = try? JSONDecoder().decode(Header.self, from: data).schemaVersion, version > LumenTheme.currentSchemaVersion {
            throw ReportError("needs a newer Lumen (theme format \(version))")
        }
        return try LumenTheme.reading(data)
    }

    /// Lets other themes inherit from the file at `path`. Returns why they can't, if they can't.
    @discardableResult
    func offer(_ path: String) -> String? {
        let key = Self.key(path)
        if let known = offered[key] { return known }
        var reason: String?
        do {
            let theme = try theme(at: path)
            if registry.theme(id: theme.id) != nil {
                reason = "id “\(theme.id)” is a built-in theme's, and that is the one other themes inherit"
            } else {
                parents[theme.id, default: []].append((Self.name(path), theme))
            }
        } catch {
            reason = describe(error)
            unreadable.append(Self.name(path))
        }
        offered[key] = reason
        return reason
    }

    /// The one theme `id` names; `nil` when there is none, or more than one file claims it.
    func parent(_ id: String) -> LumenTheme? {
        if let builtIn = registry.theme(id: id) { return builtIn }
        guard let files = parents[id], files.count == 1 else { return nil }
        return files[0].theme
    }

    /// `theme` with its parents merged in: `siblings` (the other themes of its own file) come first.
    func flattened(_ theme: LumenTheme, siblings: [String: LumenTheme] = [:]) throws -> LumenTheme {
        try explaining { try theme.flattened { siblings[$0] ?? parent($0) } }
    }

    /// Runs `body`; when it fails for want of a parent, the error says what would help.
    func explaining<Value>(_ body: () throws -> Value) throws -> Value {
        do {
            return try body()
        } catch let error as LumenTheme.InheritanceError {
            guard case .unknownParent(let id) = error else { throw ReportError("it \(error)") }
            if let files = parents[id] {
                throw ReportError("it inherits \(id), and \(files.count) files declare that id: \(files.map(\.file).joined(separator: ", "))")
            }
            let hint = unreadable.isEmpty ? "name its file with --parent <file>" : "\(unreadable.joined(separator: ", ")) can't be read"
            throw ReportError("it \(error); \(hint)")
        }
    }
}

/// Takes the `--parent <file>` options out of a command's arguments.
func takeParents(_ arguments: inout [String]) -> [String] {
    var parents: [String] = []
    while let index = arguments.firstIndex(of: "--parent") {
        guard index + 1 < arguments.count else { usage() }
        parents.append(arguments[index + 1])
        arguments.removeSubrange(index...index + 1)
    }
    return parents
}
