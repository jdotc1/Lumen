import Foundation
import LumenTokens

/// lumen-theme: validate theme files and export Lumen's reference artifacts, without an app.
///
///   lumen-theme validate <file.json>...   exit 1 if any file has errors (warnings are printed)
///   lumen-theme export <directory>        write builtin-themes.json, theme.schema.json, token-reference.md
///   lumen-theme export --format …, import, diff, contrast   see Docs/reference/theme-cli.md
///
/// A theme may inherit from a built-in theme, from another file `validate` is given, or from a file named with
/// `--parent <file>` (more than once for several).
///
/// Checks use Lumen's core registry. An app's own roles are validated by that app's tests, which
/// build its registry; here they are reported as unknown keys (warnings), never as errors.

let arguments = Array(CommandLine.arguments.dropFirst())
let registry = LumenRegistry.core

func usage() -> Never {
    printError("usage: lumen-theme validate <file.json>... [--parent <file>]... | lumen-theme export <directory> | lumen-theme export --format dtcg [<theme>|--all] <dir> | lumen-theme export --format css <theme> <file> | lumen-theme import --format dtcg <file> [-o <theme.json>] | lumen-theme diff <a> <b> [--format markdown|json] | lumen-theme contrast <theme> [--format markdown|json]; a command that takes a theme file also takes --parent <file>")
    exit(2)
}

func printError(_ message: String) {
    FileHandle.standardError.write(Data((message + "\n").utf8))
}

/// The decoder's own reason and where in the file, not Foundation's generic "isn't in the correct format".
func describe(_ error: any Error) -> String {
    if let error = error as? LumenTheme.InheritanceError { return "it \(error)" }
    guard let error = error as? DecodingError else { return error.localizedDescription }
    func path(_ context: DecodingError.Context) -> String {
        let keys = context.codingPath.map { $0.intValue.map { "[\($0)]" } ?? $0.stringValue }
        return keys.isEmpty ? "" : " at \(keys.joined(separator: "."))"
    }
    switch error {
    case .dataCorrupted(let context): return context.debugDescription + path(context)
    case .keyNotFound(let key, let context): return "missing “\(key.stringValue)”" + path(context)
    case .typeMismatch(_, let context), .valueNotFound(_, let context): return context.debugDescription + path(context)
    @unknown default: return error.localizedDescription
    }
}

switch arguments.first {
case "diff", "contrast":
    do {
        try runReport(arguments[0], arguments: Array(arguments.dropFirst()), registry: registry)
    } catch {
        printError("\(arguments[0]) failed: \(describe(error))"); exit(1)
    }
case "validate":
    var paths = Array(arguments.dropFirst())
    let parents = takeParents(&paths)
    guard !paths.isEmpty, let files = try? ThemeFiles(registry: registry) else { usage() }
    var failed = false
    for path in parents {
        guard let reason = files.offer(path) else { continue }
        printError("✗ \(ThemeFiles.name(path)): \(reason)"); failed = true
    }
    for path in paths { files.offer(path) }
    for path in paths {
        let file = ThemeFiles.name(path)
        do {
            let theme = try files.theme(at: path)
            var issues = try LumenValidator.issues(for: files.flattened(theme), in: registry)
            for field in LumenValidator.unreportedFields(in: theme) {
                issues.insert(LumenIssue(.warning, .light, token: nil, "“\(field)” is not a theme field; it is ignored"), at: 0)
            }
            if registry.theme(id: theme.id) != nil {
                issues.insert(LumenIssue(.warning, .light, token: nil, "id “\(theme.id)” is a built-in theme's; apps will rename it on import"), at: 0)
            }
            let errors = issues.filter { $0.severity == .error }
            print("\(errors.isEmpty ? "✓" : "✗") \(file): \(theme.name), \(errors.count) errors, \(issues.count - errors.count) warnings")
            for issue in issues { print("    \(issue.severity == .error ? "error" : "warning") [\(issue.appearance)] \(issue.message)") }
            failed = failed || !errors.isEmpty
        } catch {
            printError("✗ \(file): \(describe(error))"); failed = true
        }
    }
    exit(failed ? 1 : 0)
case "export", "import":
    do {
        try runInterchange(arguments[0], arguments: Array(arguments.dropFirst()), registry: registry)
    } catch {
        printError("\(arguments[0]) failed: \(describe(error))"); exit(1)
    }
default:
    usage()
}
