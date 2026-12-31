import CoreTransferable
import Foundation
import LumenTokens
import UniformTypeIdentifiers

// The user theme library: loading with per-file problems, import, export, removal, saving, and
// live reload when the themes folder changes. Theme files are plain `LumenTheme` JSON (the schema
// `LumenExport.themeSchemaJSON` publishes).

/// A theme file that could not be loaded, and why, in words a theme author can act on.
public struct LumenThemeFileProblem: Hashable, Sendable, Identifiable {
    public let file: String
    public let reason: String
    public var id: String { file + reason }

    public init(file: String, reason: String) {
        self.file = file
        self.reason = reason
    }
}

/// The result of reading a themes folder.
public struct LumenUserThemeLibrary: Sendable {
    /// Loaded themes, flattened (inheritance merged in), in file-name order.
    public var themes: [LumenTheme] = []
    /// The file each loaded theme came from.
    public var files: [String: URL] = [:]
    public var problems: [LumenThemeFileProblem] = []
    /// Every id a file in the folder declares, loaded or not: a file that fails to load still owns
    /// its id, so a new theme mustn't take it.
    public var reservedIDs: Set<String> = []

    public init() {}
}

public enum LumenThemeImportError: LocalizedError, Equatable {
    case unreadable(String)
    case newerSchema(Int)
    case inheritance(String)
    case builtIn
    /// The file was written but the theme didn't load (the reason is the folder's problem for it).
    case didNotLoad(String)

    public var errorDescription: String? {
        switch self {
        case .unreadable(let reason): lumenLocalized(String(localized: "This file isn’t a theme: %@", defaultValue: "This file isn’t a theme: \(reason)", bundle: .module, comment: "ThemeLibrary message; placeholders contain the related value."))
        case .newerSchema(let version): lumenLocalized(String(localized: "This theme needs a newer version of the app (theme format %lld).", defaultValue: "This theme needs a newer version of the app (theme format \(version)).", bundle: .module, comment: "ThemeLibrary message; placeholders contain the related value."))
        case .inheritance(let reason): lumenLocalized(String(localized: "This theme can’t be loaded: it %@.", defaultValue: "This theme can’t be loaded: it \(reason).", bundle: .module, comment: "ThemeLibrary message; placeholders contain the related value."))
        case .builtIn: lumenLocalized(String(localized: "Built-in themes can’t be removed.", bundle: .module, comment: "ThemeLibrary message; placeholders contain the related value."))
        case .didNotLoad(let reason): lumenLocalized(String(localized: "The theme was saved but can’t be loaded: %@.", defaultValue: "The theme was saved but can’t be loaded: \(reason).", bundle: .module, comment: "ThemeLibrary message; placeholders contain the related value."))
        }
    }
}

/// Reading, writing and checking theme files. Pure functions of their inputs; the store's
/// library methods build on them.
public enum LumenThemeLibrary {
    /// Theme files are a few KB; anything far larger is not a theme and is not read.
    public static let maximumThemeFileSize = 512 * 1024

    /// Why `url` is not read at all, or `nil` when it may be: links are refused (a theme file is
    /// a plain file the user owns), and so is a file whose size can't be read or is too large.
    public static func refusal(for url: URL) -> String? {
        guard let values = try? url.resourceValues(forKeys: [.isSymbolicLinkKey, .isRegularFileKey, .fileSizeKey]) else {
            return lumenLocalized(String(localized: "the file can’t be read", bundle: .module, comment: "ThemeLibrary message; placeholders contain the related value."))
        }
        if values.isSymbolicLink == true { return lumenLocalized(String(localized: "the file is a symbolic link; copy the theme into the folder instead", bundle: .module, comment: "ThemeLibrary message; placeholders contain the related value.")) }
        guard values.isRegularFile == true, let size = values.fileSize else { return lumenLocalized(String(localized: "the file can’t be read", bundle: .module, comment: "ThemeLibrary message; placeholders contain the related value.")) }
        if size > maximumThemeFileSize {
            return lumenLocalized(String(localized: "the file is larger than %lld KB; a theme is a few KB of colors", defaultValue: "the file is larger than \(maximumThemeFileSize / 1024) KB; a theme is a few KB of colors", bundle: .module, comment: "ThemeLibrary message; placeholders contain the related value."))
        }
        return nil
    }

    /// Decodes every `*.json` theme in `directory` and resolves `inherits`. A file is skipped,
    /// logged and reported when it fails to decode, uses a newer schema, reuses a built-in or
    /// already-loaded id, or has a missing parent or an inheritance cycle.
    public static func load(from directory: URL, registry: LumenRegistry) -> LumenUserThemeLibrary {
        guard let urls = try? FileManager.default.contentsOfDirectory(
            at: directory, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]
        ) else { return LumenUserThemeLibrary() }
        var problems: [LumenThemeFileProblem] = []
        func skip(_ url: URL, _ reason: String) {
            LumenThemeStore.log.error("Skipping theme \(url.lastPathComponent, privacy: .public): \(reason, privacy: .public)")
            problems.append(LumenThemeFileProblem(file: url.lastPathComponent, reason: reason))
        }
        // Every built-in id is reserved, including themes a pack hides from the gallery.
        let builtInIDs = Set(registry.builtInThemes.map(\.id))
        var seenIDs = builtInIDs
        var decoded: [(LumenTheme, URL?)] = []
        for url in urls.filter({ $0.pathExtension.lowercased() == "json" }).sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
            if let refusal = refusal(for: url) {
                skip(url, refusal)
                continue
            }
            do {
                let theme = registry.migratingRenamedKeys(in: try decodeTheme(Data(contentsOf: url)))
                guard seenIDs.insert(theme.id).inserted else {
                    skip(url, builtInIDs.contains(theme.id)
                         ? lumenLocalized(String(localized: "the id %@ belongs to a built-in theme", defaultValue: "the id \(theme.id) belongs to a built-in theme", bundle: .module, comment: "ThemeLibrary message; placeholders contain the related value."))
                         : lumenLocalized(String(localized: "another theme file already uses the id %@", defaultValue: "another theme file already uses the id \(theme.id)", bundle: .module, comment: "ThemeLibrary message; placeholders contain the related value.")))
                    continue
                }
                decoded.append((theme, url))
            } catch let error as LumenThemeImportError {
                skip(url, error.errorDescription ?? "\(error)")
            } catch {
                skip(url, error.localizedDescription)
            }
        }
        var library = resolvingInheritance(decoded, registry: registry)
        library.problems = problems + library.problems
        library.reservedIDs = seenIDs.subtracting(builtInIDs)
        return library
    }

    /// Merges each theme's `inherits` chain; parents may be any built-in (hidden ones too) or
    /// other themes in the list. A theme with a missing parent or a cycle is reported rather
    /// than loaded half resolved.
    public static func resolvingInheritance(_ themes: [(LumenTheme, URL?)], registry: LumenRegistry) -> LumenUserThemeLibrary {
        var byID: [String: LumenTheme] = [:]
        for theme in registry.builtInThemes + themes.map(\.0) where byID[theme.id] == nil {
            byID[theme.id] = theme
        }
        var library = LumenUserThemeLibrary()
        for (theme, url) in themes {
            do {
                let flattened = try theme.flattened { byID[$0] }
                try validateMetrics(flattened, registry: registry)
                library.themes.append(flattened)
                if let url { library.files[theme.id] = url }
            } catch {
                let name = url?.lastPathComponent ?? theme.id
                LumenThemeStore.log.error("Skipping theme \(name, privacy: .public): \(String(describing: error), privacy: .public)")
                let reason = (error as? LumenThemeImportError)?.errorDescription ?? lumenLocalized(String(localized: "it %@", defaultValue: "it \(String(describing: error))", bundle: .module, comment: "ThemeLibrary message; placeholders contain the related value."))
                library.problems.append(LumenThemeFileProblem(file: name, reason: reason))
            }
        }
        return library
    }

    /// Refuses invalid or pack-locked metrics through the same error path as a malformed import.
    /// Call after inheritance so parent values cannot bypass an app's locks.
    static func validateMetrics(_ theme: LumenTheme, registry: LumenRegistry) throws {
        let issues = LumenValidator.metricIssues(in: theme, registry: registry)
        guard issues.isEmpty else {
            throw LumenThemeImportError.unreadable(issues.map(\.message).joined(separator: "; "))
        }
    }

    /// Decodes one theme file and checks its schema version. The theme keeps the file for `encodeTheme`:
    /// its spelling, the optional keys it omits, and the entries Lumen doesn't know.
    public static func decodeTheme(_ data: Data) throws -> LumenTheme {
        // Read only the version first: future schemas may change even required fields' shapes.
        struct Header: Decodable { let schemaVersion: Int? }
        var theme: LumenTheme
        do {
            let version = try JSONDecoder().decode(Header.self, from: data).schemaVersion ?? 1
            guard version <= LumenTheme.currentSchemaVersion else {
                throw LumenThemeImportError.newerSchema(version)
            }
            theme = try LumenTheme.reading(data)
        } catch let error as LumenThemeImportError {
            throw error
        } catch let DecodingError.keyNotFound(key, _) {
            throw LumenThemeImportError.unreadable(lumenLocalized(String(localized: "“%@” is missing", defaultValue: "“\(key.stringValue)” is missing", bundle: .module, comment: "ThemeLibrary message; placeholders contain the related value.")))
        } catch let DecodingError.dataCorrupted(context) {
            throw LumenThemeImportError.unreadable(context.debugDescription)
        } catch let DecodingError.typeMismatch(_, context) {
            throw LumenThemeImportError.unreadable(lumenLocalized(String(localized: "unexpected value at %@", defaultValue: "unexpected value at \(context.codingPath.map(\.stringValue).joined(separator: "."))", bundle: .module, comment: "ThemeLibrary message; placeholders contain the related value.")))
        } catch {
            throw LumenThemeImportError.unreadable(error.localizedDescription)
        }
        guard theme.schemaVersion <= LumenTheme.currentSchemaVersion else {
            throw LumenThemeImportError.newerSchema(theme.schemaVersion)
        }
        return theme
    }

    /// Returns an unchanged file byte for byte. A changed one keeps every entry the change doesn't touch,
    /// also those Lumen doesn't know, in sorted order. A theme made in code is encoded in the canonical
    /// format. Schema 1 remains 1 until metrics are present.
    public static func encodeTheme(_ theme: LumenTheme) throws -> Data {
        try theme.fileData() ?? canonicalEncoding(theme)
    }

    private static func canonicalEncoding(_ theme: LumenTheme) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(theme)
    }

    /// A file name for a theme id: letters, digits, dots and hyphens kept, anything else a hyphen,
    /// and no leading dot (the folder skips hidden files, so the theme would never load).
    public static func fileSlug(_ id: String) -> String {
        let slug = String(String(id.map { $0.isLetter || $0.isNumber || $0 == "." || $0 == "-" ? $0 : "-" }).drop { $0 == "." })
        return slug.isEmpty ? "theme" : slug
    }

    /// Name, size and modification date of every theme file in `directory`. The folder watch
    /// reloads only when this changes, so Finder's `.DS_Store` and other files don't.
    public static func folderFingerprint(_ directory: URL) -> [String] {
        let keys: [URLResourceKey] = [.fileSizeKey, .contentModificationDateKey]
        let urls = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: keys,
                                                                   options: [.skipsHiddenFiles])) ?? []
        return urls.filter { $0.pathExtension.lowercased() == "json" }.map { url in
            let values = try? url.resourceValues(forKeys: Set(keys))
            return "\(url.lastPathComponent)|\(values?.fileSize ?? -1)|\(values?.contentModificationDate?.timeIntervalSinceReferenceDate ?? 0)"
        }.sorted()
    }

    /// The id an imported theme takes: a built-in's id (an exported built-in coming back) moves
    /// out of the reserved namespace to `user.<last component>`, so it becomes the user's own.
    public static func importedID(for id: String, registry: LumenRegistry) -> String {
        guard registry.theme(id: id) != nil else { return id }
        return "user." + (id.split(separator: ".").last.map(String.init) ?? id)
    }

    // MARK: Editor

    /// What the editor shows while editing: `base` (already flattened by the store) with the
    /// overrides on top. Normal-color overrides sit above the base's contrast overlays too,
    /// exactly as a saved child resolves inheritance.
    public static func editorPreview(name: String, inheriting base: LumenTheme,
                                     overrides: [Bool: [LumenToken: LumenColor]]) -> LumenTheme {
        var theme = base
        theme.id = LumenThemeEditorSession.draftID
        theme.name = name
        theme.inherits = nil
        for (dark, colors) in overrides where !colors.isEmpty {
            let layer = palette(colors)
            if dark {
                theme.dark = (theme.dark ?? LumenPalette()).merging(layer)
                theme.darkHighContrast = theme.darkHighContrast?.merging(layer)
            } else {
                theme.light = (theme.light ?? LumenPalette()).merging(layer)
                theme.lightHighContrast = theme.lightHighContrast?.merging(layer)
            }
        }
        return theme
    }

    /// The theme file the editor saves: `inherits` = `base`, holding only the overrides, with an
    /// id that does not collide with `existingIDs`.
    public static func partialTheme(name: String, inheriting base: LumenTheme, overrides: [Bool: [LumenToken: LumenColor]],
                                    existingIDs: Set<String>) -> LumenTheme {
        func variant(_ dark: Bool) -> LumenPalette? {
            guard let colors = overrides[dark], !colors.isEmpty else { return nil }
            return palette(colors)
        }
        let slug = String(name.lowercased().map { $0.isLetter || $0.isNumber ? $0 : "-" })
        var id = "user.\(slug)"
        var suffix = 2
        while existingIDs.contains(id) { id = "user.\(slug)-\(suffix)"; suffix += 1 }
        return LumenTheme(id: id, name: name, summary: lumenLocalized(String(localized: "Based on %@.", defaultValue: "Based on \(base.name).", bundle: .module, comment: "ThemeLibrary message; placeholders contain the related value.")), colorSpace: base.colorSpace,
                          inherits: base.id, light: variant(false), dark: variant(true))
    }

    /// Editor preview including independent Increase Contrast edits and metric overrides.
    public static func editorPreview(name: String, inheriting base: LumenTheme,
                                     overrides: [Bool: [LumenToken: LumenColor]],
                                     highContrastOverrides: [Bool: [LumenToken: LumenColor]],
                                     metrics: LumenThemeMetrics?) -> LumenTheme {
        var theme = editorPreview(name: name, inheriting: base, overrides: overrides)
        applyHighContrast(highContrastOverrides, to: &theme)
        theme.metrics = normalizedMetrics((base.metrics ?? LumenThemeMetrics()).merging(metrics))
        return theme
    }

    /// A partial editor file with metrics only when a member is explicitly set.
    public static func partialTheme(name: String, inheriting base: LumenTheme,
                                    overrides: [Bool: [LumenToken: LumenColor]],
                                    highContrastOverrides: [Bool: [LumenToken: LumenColor]],
                                    metrics: LumenThemeMetrics?, existingIDs: Set<String>) -> LumenTheme {
        var theme = partialTheme(name: name, inheriting: base, overrides: overrides, existingIDs: existingIDs)
        applyHighContrast(highContrastOverrides, to: &theme)
        theme.metrics = normalizedMetrics(metrics)
        return theme
    }

    static func normalizedMetrics(_ metrics: LumenThemeMetrics?) -> LumenThemeMetrics? {
        guard let metrics, !metrics.keys.isEmpty else { return nil }
        return metrics
    }

    static func applyHighContrast(_ overrides: [Bool: [LumenToken: LumenColor]], to theme: inout LumenTheme) {
        for (dark, colors) in overrides where !colors.isEmpty {
            let layer = palette(colors)
            if dark {
                theme.darkHighContrast = (theme.darkHighContrast ?? LumenPalette()).merging(layer)
            } else {
                theme.lightHighContrast = (theme.lightHighContrast ?? LumenPalette()).merging(layer)
            }
        }
    }

    private static func palette(_ colors: [LumenToken: LumenColor]) -> LumenPalette {
        LumenPalette(colors: Dictionary(uniqueKeysWithValues: colors.map { ($0.key.rawValue, $0.value) }))
    }
}

/// The colors a theme sets itself, by look.
typealias LumenThemeColors = [LumenAppearance: [LumenToken: LumenColor]]

extension LumenTheme {
    /// The palette that holds a theme's own colors for `appearance`.
    static func ownPalette(for appearance: LumenAppearance) -> WritableKeyPath<LumenTheme, LumenPalette?> {
        switch (appearance.isDark, appearance.isHighContrast) {
        case (false, false): \.light
        case (true, false): \.dark
        case (false, true): \.lightHighContrast
        case (true, true): \.darkHighContrast
        }
    }

    var ownColors: LumenThemeColors {
        Dictionary(uniqueKeysWithValues: LumenAppearance.all.compactMap { appearance in
            self[keyPath: Self.ownPalette(for: appearance)].map { palette in
                (appearance, Dictionary(uniqueKeysWithValues: palette.colors.map { (LumenToken($0.key), $0.value) }))
            }
        })
    }

    /// This theme with every difference between `old` and `new` made in its own palettes, and the rest as it is.
    /// A palette is added only for a color, and one that loses its last color stays: the theme still has that look.
    ///
    /// - Parameter convert: takes a color of `new` to this theme's color space.
    func applying(from old: LumenThemeColors, to new: LumenThemeColors, in registry: LumenRegistry,
                  convert: (LumenColor) -> LumenColor = { $0 }) -> LumenTheme {
        var theme = self
        for appearance in LumenAppearance.all {
            let before = old[appearance] ?? [:], after = new[appearance] ?? [:], path = Self.ownPalette(for: appearance)
            for token in Set(before.keys).union(after.keys) where before[token] != after[token] {
                // Under a name it used to have, the old color would come back.
                for (name, current) in registry.renamedKeys where current == token { theme[keyPath: path]?[LumenToken(name)] = nil }
                if let color = after[token] {
                    var palette = theme[keyPath: path] ?? LumenPalette()
                    palette[token] = convert(color)
                    theme[keyPath: path] = palette
                } else {
                    theme[keyPath: path]?[token] = nil
                }
            }
        }
        return theme
    }
}

extension LumenThemeMetrics {
    /// This layer with every setting that differs between `old` and `new` as `new` has it, and the rest as it is.
    func applying(from old: LumenThemeMetrics, to new: LumenThemeMetrics) -> LumenThemeMetrics {
        var metrics = self
        func change(_ path: WritableKeyPath<LumenThemeMetrics, (some Equatable)?>) {
            if old[keyPath: path] != new[keyPath: path] { metrics[keyPath: path] = new[keyPath: path] }
        }
        change(\.radiusProfile)
        change(\.typeScale)
        change(\.spacingScale)
        change(\.motion)
        change(\.depth)
        return metrics
    }
}

/// A user theme that was loaded and whose file has gone since, or doesn't load any more.
struct LumenThemeFileGone: LocalizedError {
    var errorDescription: String? {
        lumenLocalized(String(localized: "The theme’s file is gone or no longer loads, so it can’t be changed.", bundle: .module, comment: "ThemeLibrary message."))
    }
}

// MARK: Store operations

extension LumenThemeStore {
    /// Copies a theme file into the themes folder, loads it and selects it for the window. An id
    /// that is already taken gets a numeric suffix, so importing never replaces an existing theme.
    /// A file of design tokens (DTCG) is read too, by the names in Docs/reference/dtcg.md. One that Lumen didn't
    /// write gets its name from the file, and the colors that it leaves out from the app's first theme.
    @discardableResult
    public func importTheme(from source: URL) throws -> LumenTheme { try importThemeFile(from: source).theme }

    /// `unused`: what a file of design tokens holds that a theme can't.
    func importThemeFile(from source: URL) throws -> (theme: LumenTheme, unused: [String]) {
        let scoped = source.startAccessingSecurityScopedResource()
        defer { if scoped { source.stopAccessingSecurityScopedResource() } }
        if let refusal = LumenThemeLibrary.refusal(for: source) {
            throw LumenThemeImportError.unreadable(refusal)
        }
        let data = try Data(contentsOf: source)
        let current = themes
        var unused: [String] = []
        let read: LumenTheme
        if LumenDTCG.holdsTokens(data) {
            (read, unused) = try themeFromTokens(data, name: source.lastPathComponent) { id in registry.theme(id: id) ?? current.first { $0.id == id } }
        } else {
            read = try LumenThemeLibrary.decodeTheme(data)
        }
        var theme = registry.migratingRenamedKeys(in: read)
        theme.id = LumenThemeLibrary.importedID(for: theme.id, registry: registry)
        let taken = takenThemeIDs
        if taken.contains(theme.id) {
            var suffix = 2
            while taken.contains("\(theme.id)-\(suffix)") { suffix += 1 }
            theme.id = "\(theme.id)-\(suffix)"
            theme.name = "\(theme.name) \(suffix)"
        }
        do {
            let flattened = try theme.flattened { id in registry.theme(id: id) ?? current.first { $0.id == id } }
            try LumenThemeLibrary.validateMetrics(flattened, registry: registry)
        } catch let error as LumenThemeImportError {
            throw error
        } catch {
            throw LumenThemeImportError.inheritance("\(error)")
        }
        let url = try writeNewTheme(theme)
        try loadWrittenTheme(theme.id, from: url)
        return (theme, unused)
    }

    private func themeFromTokens(_ data: Data, name file: String, parent: (String) -> LumenTheme?) throws -> (LumenTheme, [String]) {
        let result: LumenDTCG.ImportResult
        do {
            result = try LumenDTCG.importTheme(data, in: registry, parent: parent)
        } catch {
            throw LumenThemeImportError.unreadable(error.localizedDescription)
        }
        var theme = result.theme
        let isForeign = !LumenDTCG.isExport(data)
        if isForeign {
            guard [theme.light, theme.dark, theme.lightHighContrast, theme.darkHighContrast].contains(where: { $0?.colors.isEmpty == false }) || theme.metrics != nil else {
                throw LumenThemeImportError.unreadable(lumenLocalized(String(localized: "none of its tokens has a name this app knows", bundle: .module, comment: "ThemeLibrary message.")))
            }
            var name = file
            // Only the endings go: a name may have dots of its own.
            for ending in [".json", ".tokens"] where name.lowercased().hasSuffix(ending) { name.removeLast(ending.count) }
            if !name.isEmpty {
                theme.name = name
                theme.id = LumenThemeLibrary.fileSlug(name)
            }
            theme.inherits = (themes.first { registry.theme(id: $0.id) != nil } ?? registry.builtInThemes.first)?.id
        }
        let prefix = "DTCG "
        return (theme, result.issues.compactMap { issue in
            guard issue.message.hasPrefix(prefix), !(isForeign && issue.message.hasPrefix(prefix + "$extensions:")) else { return nil }
            return String(issue.message.dropFirst(prefix.count))
        })
    }

    /// Every id a new theme mustn't take: loaded themes, built-ins (hidden ones too), and ids
    /// declared by files in the folder that didn't load.
    var takenThemeIDs: Set<String> {
        Set(themes.map(\.id)).union(registry.builtInThemes.map(\.id)).union(state.withLock { $0.reservedIDs })
    }

    /// Reloads after writing `url` and selects `id`, or reports why the new theme didn't load.
    private func loadWrittenTheme(_ id: LumenTheme.ID, from url: URL) throws {
        reloadUserThemes()
        watchThemesDirectory()
        guard themes.contains(where: { $0.id == id }) else {
            let reason = themeFileProblems.first { $0.file == url.lastPathComponent }?.reason ?? lumenLocalized(String(localized: "the folder didn’t load it", bundle: .module, comment: "ThemeLibrary message; placeholders contain the related value."))
            throw LumenThemeImportError.didNotLoad(reason)
        }
        select(id)
    }

    /// Moves a user theme's file to the Trash (recoverable from Finder) and reloads. Themes that
    /// inherit from it then fail to load and show up in `themeFileProblems`. Tests pass a
    /// `remove` that deletes a temporary file instead.
    public func moveUserThemeToTrash(
        _ id: LumenTheme.ID,
        remove: (URL) throws -> Void = { try FileManager.default.trashItem(at: $0, resultingItemURL: nil) }
    ) throws {
        try remove(ownFile(of: id))
        reloadUserThemes()
    }

    /// Renames a user theme: its file keeps its place and id, only the display name changes.
    public func renameUserTheme(_ id: LumenTheme.ID, to name: String) throws {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw LumenThemeImportError.unreadable(lumenLocalized(String(localized: "a theme needs a name", bundle: .module, comment: "ThemeLibrary message; placeholders contain the related value."))) }
        try rewriteUserTheme(id) { $0.name = trimmed }
    }

    /// Saves `overrides` into a user theme's own file (editing in place) rather than as a new theme.
    /// The file keeps its id, name, parent and any colors the overrides don't touch.
    public func updateUserTheme(_ id: LumenTheme.ID, overrides: [Bool: [LumenToken: LumenColor]]) throws {
        try rewriteUserTheme(id) { theme in
            for (dark, colors) in overrides where !colors.isEmpty {
                var palette = (dark ? theme.dark : theme.light) ?? LumenPalette()
                for (token, color) in colors { palette[token] = color }
                if dark { theme.dark = palette } else { theme.light = palette }
            }
        }
    }

    /// Saves all editor edits, replacing the file's own metric layer so Reset can inherit again.
    public func updateUserTheme(_ id: LumenTheme.ID, overrides: [Bool: [LumenToken: LumenColor]],
                                highContrastOverrides: [Bool: [LumenToken: LumenColor]],
                                metrics: LumenThemeMetrics?) throws {
        try rewriteUserTheme(id) { theme in
            for (dark, colors) in overrides where !colors.isEmpty {
                var palette = (dark ? theme.dark : theme.light) ?? LumenPalette()
                for (token, color) in colors { palette[token] = color }
                if dark { theme.dark = palette } else { theme.light = palette }
                // Match child inheritance and the editor preview for normal color edits.
                let layer = LumenPalette(colors: Dictionary(uniqueKeysWithValues: colors.map { ($0.key.rawValue, $0.value) }))
                if dark { theme.darkHighContrast = theme.darkHighContrast?.merging(layer) }
                else { theme.lightHighContrast = theme.lightHighContrast?.merging(layer) }
            }
            LumenThemeLibrary.applyHighContrast(highContrastOverrides, to: &theme)
            theme.metrics = LumenThemeLibrary.normalizedMetrics(metrics)
        }
    }

    /// Makes an editing session's changes in a user theme's own file as it is now: only the colors (in `space`)
    /// and metrics that differ between `old` and `new` are touched.
    func updateUserTheme(_ id: LumenTheme.ID, colors old: LumenThemeColors, to new: LumenThemeColors, in space: LumenColorSpace,
                         metrics oldMetrics: LumenThemeMetrics, to newMetrics: LumenThemeMetrics) throws {
        try rewriteUserTheme(id) { theme in
            let own = try theme.flattened(lookup: parentTheme).colorSpace
            theme = theme.applying(from: old, to: new, in: registry) { $0.converted(from: space, to: own) }
            theme.metrics = LumenThemeLibrary.normalizedMetrics((theme.metrics ?? LumenThemeMetrics()).applying(from: oldMetrics, to: newMetrics))
        }
    }

    /// The theme a file's `inherits` names: a built-in one (hidden ones too) or a loaded user theme.
    func parentTheme(_ id: LumenTheme.ID) -> LumenTheme? {
        registry.theme(id: id) ?? themes.first { $0.id == id }
    }

    /// The file of a user theme, for changing it.
    private func ownFile(of id: LumenTheme.ID) throws -> URL {
        if let url = userThemeFile(for: id) { return url }
        if registry.theme(id: id) != nil { throw LumenThemeImportError.builtIn }
        throw LumenThemeFileGone()
    }

    /// Reads a user theme's file as written (inheritance not merged), changes it, checks it still
    /// loads, and writes it back atomically.
    private func rewriteUserTheme(_ id: LumenTheme.ID, _ change: (inout LumenTheme) throws -> Void) throws {
        let url = try ownFile(of: id)
        var theme = try LumenThemeLibrary.decodeTheme(Data(contentsOf: url))
        do {
            try change(&theme)
            let flattened = try theme.flattened(lookup: parentTheme)
            try LumenThemeLibrary.validateMetrics(flattened, registry: registry)
        } catch let error as LumenThemeImportError {
            throw error
        } catch {
            throw LumenThemeImportError.inheritance("\(error)")
        }
        try LumenThemeLibrary.encodeTheme(theme).write(to: url, options: .atomic)
        reloadUserThemes()
    }

    /// Moves a theme file that failed to load (see `themeFileProblems`) to the Trash and reloads.
    public func moveProblemFileToTrash(
        _ problem: LumenThemeFileProblem,
        remove: (URL) throws -> Void = { try FileManager.default.trashItem(at: $0, resultingItemURL: nil) }
    ) throws {
        let url = themesDirectory.appending(path: problem.file)
        // Only a file directly in the themes folder, named as the problem names it.
        guard url.deletingLastPathComponent().standardizedFileURL == themesDirectory.standardizedFileURL,
              FileManager.default.fileExists(atPath: url.path) else {
            throw LumenThemeImportError.unreadable(lumenLocalized(String(localized: "%@ isn’t in the themes folder", defaultValue: "\(problem.file) isn’t in the themes folder", bundle: .module, comment: "ThemeLibrary message; placeholders contain the related value.")))
        }
        try remove(url)
        reloadUserThemes()
    }

    /// Writes an editable copy of `theme` into the themes folder, loads it and selects it.
    /// Returns the new file's URL so the caller can reveal it.
    @discardableResult
    public func duplicate(_ theme: LumenTheme) throws -> URL {
        let existingIDs = takenThemeIDs
        var index = 1
        var candidate: String { "user.\(theme.id.split(separator: ".").last ?? "theme").copy\(index)" }
        while existingIDs.contains(candidate) { index += 1 }
        var copy = theme
        copy.id = candidate
        copy.name = index > 1 ? lumenLocalized(String(localized: "%@ Copy %lld", defaultValue: "\(theme.name) Copy \(index)", bundle: .module, comment: "Original theme name and numbered copy suffix.")) : lumenLocalized(String(localized: "%@ Copy", defaultValue: "\(theme.name) Copy", bundle: .module, comment: "Original theme name and copy suffix."))
        copy.summary = lumenLocalized(String(localized: "Your copy of %@. Edit the JSON, then choose Reload Themes.", defaultValue: "Your copy of \(theme.name). Edit the JSON, then choose Reload Themes.", bundle: .module, comment: "ThemeLibrary message; placeholders contain the related value."))
        let url = try writeNewTheme(copy)
        try loadWrittenTheme(copy.id, from: url)
        return url
    }

    /// Saves `overrides` on `base` as a new theme, reloads and selects it, and returns the file URL.
    /// On a built-in, the file holds only the overrides (`inherits` = `base`). On a user theme it
    /// holds every color: customizing a customization doesn't stack inheritance (which has a depth
    /// limit) or depend on the earlier file staying put. Existing files are never replaced.
    @discardableResult
    public func saveUserTheme(name: String, inheriting base: LumenTheme, overrides: [Bool: [LumenToken: LumenColor]]) throws -> URL {
        let taken = takenThemeIDs
        var theme = LumenThemeLibrary.partialTheme(name: name, inheriting: base, overrides: overrides, existingIDs: taken)
        if userThemeFile(for: base.id) != nil {
            var complete = LumenThemeLibrary.editorPreview(name: name, inheriting: base, overrides: overrides)
            complete.id = theme.id
            complete.summary = theme.summary
            theme = complete
        }
        do {
            let flattened = try theme.flattened(lookup: parentTheme)
            try LumenThemeLibrary.validateMetrics(flattened, registry: registry)
        } catch let error as LumenThemeImportError {
            throw error
        } catch {
            throw LumenThemeImportError.inheritance("\(error)")
        }
        let url = try writeNewTheme(theme)
        try loadWrittenTheme(theme.id, from: url)
        return url
    }

    /// Saves independent Increase Contrast edits and the explicitly selected metric layer.
    @discardableResult
    public func saveUserTheme(name: String, inheriting base: LumenTheme,
                              overrides: [Bool: [LumenToken: LumenColor]],
                              highContrastOverrides: [Bool: [LumenToken: LumenColor]],
                              metrics: LumenThemeMetrics?) throws -> URL {
        var theme = LumenThemeLibrary.partialTheme(name: name, inheriting: base, overrides: overrides,
            highContrastOverrides: highContrastOverrides, metrics: metrics, existingIDs: takenThemeIDs)
        // A base that is no theme of the registry or the store (a generated seed) has no name to go by.
        if parentTheme(base.id) == nil { theme.summary = base.summary }
        // Generated seeds have no registered parent, so save their complete palettes as well.
        if userThemeFile(for: base.id) != nil || registry.theme(id: base.id) == nil {
            var complete = LumenThemeLibrary.editorPreview(name: name, inheriting: base, overrides: overrides,
                highContrastOverrides: highContrastOverrides, metrics: metrics)
            complete.id = theme.id
            complete.summary = theme.summary
            theme = complete
        }
        let url = try writeNewTheme(theme)
        try loadWrittenTheme(theme.id, from: url)
        return url
    }

    /// Publishes complete bytes without replacing any directory entry. Loaded theme ids do not
    /// reserve file names: a skipped file or a file with a different id still belongs to its
    /// author. A same-directory hard link gives the final name an atomic, exclusive creation,
    /// including when another writer wins the name or a dangling symlink already occupies it.
    @discardableResult
    public func writeNewTheme(_ theme: LumenTheme) throws -> URL {
        do {
            let flattened = try theme.flattened(lookup: parentTheme)
            try LumenThemeLibrary.validateMetrics(flattened, registry: registry)
        } catch let error as LumenThemeImportError {
            throw error
        } catch {
            throw LumenThemeImportError.inheritance("\(error)")
        }
        let manager = FileManager.default
        try manager.createDirectory(at: themesDirectory, withIntermediateDirectories: true)
        let temporary = themesDirectory.appending(path: ".\(UUID().uuidString).theme")
        try LumenThemeLibrary.encodeTheme(theme).write(to: temporary, options: .withoutOverwriting)
        defer { try? manager.removeItem(at: temporary) }
        let slug = LumenThemeLibrary.fileSlug(theme.id)
        for attempt in 1...10_000 {
            let suffix = attempt == 1 ? "" : "-\(attempt)"
            let destination = themesDirectory.appending(path: "\(slug)\(suffix).json")
            do {
                try manager.linkItem(at: temporary, to: destination)
                return destination
            } catch let error as NSError where error.domain == NSCocoaErrorDomain && error.code == NSFileWriteFileExistsError {
                continue
            }
        }
        throw CocoaError(.fileWriteFileExists, userInfo: [NSFilePathErrorKey: themesDirectory.path])
    }

    // MARK: Live reload

    /// Watches `themesDirectory` and reloads shortly after a theme file is added, removed or
    /// saved, whether the editor replaces the file or writes it in place. Does nothing until the
    /// folder exists; saving, duplicating or importing a theme starts it.
    public func watchThemesDirectory() {
        directoryWatch.withLock { watch in
            guard watch == nil else { return }
            let fingerprint = LumenThemeLibrary.folderFingerprint(themesDirectory)
            lastFolderFingerprint.withLock { $0 = fingerprint }
            watch = LumenThemeDirectoryWatch(directory: themesDirectory) { [weak self] in
                self?.directoryWatchFired()
            }
        }
    }

    private func directoryWatchFired() {
        // The watch follows the folder it opened, not the path. When that folder was deleted or
        // moved, watch the one at the path now (replaced in one step, by a sync tool or a
        // restore); with none there, stop, and start again on the next save. The fingerprint check
        // below picks up what the new folder already holds.
        directoryWatch.withLock { watch in
            guard let current = watch, !current.watchesCurrentDirectory else { return }
            watch = LumenThemeDirectoryWatch(directory: themesDirectory) { [weak self] in
                self?.directoryWatchFired()
            }
        }
        // Finder's .DS_Store and other non-theme files change the folder too; reload only when
        // a theme file was added, removed or rewritten.
        let fingerprint = LumenThemeLibrary.folderFingerprint(themesDirectory)
        guard lastFolderFingerprint.withLock({ previous in
            defer { previous = fingerprint }
            return previous != fingerprint
        }) else { return }
        reloadUserThemes()
    }
}

/// A file-system watch on one folder and the theme files in it, debounced so a burst of writes
/// reloads once. Cancelled on release.
public final class LumenThemeDirectoryWatch: Sendable {
    private let source: any DispatchSourceFileSystemObject
    /// Bumped on every event; a scheduled callback fires only if no later event superseded it.
    private let generation = LumenLock(0)
    private let fileSources = LumenLock<[any DispatchSourceFileSystemObject]>([])
    private let directory: URL
    /// The opened folder's device and inode, to tell it from another folder at the same path.
    private let device: dev_t
    private let inode: ino_t
    private let debounce: DispatchTimeInterval
    private let onChange: @Sendable () -> Void

    /// `nil` when the folder can't be opened (it doesn't exist yet).
    public init?(directory: URL, debounce: DispatchTimeInterval = .milliseconds(250), onChange: @escaping @Sendable () -> Void) {
        let descriptor = open(directory.path(percentEncoded: false), O_EVTONLY)
        guard descriptor >= 0 else { return nil }
        var metadata = stat()
        guard fstat(descriptor, &metadata) == 0 else {
            close(descriptor)
            return nil
        }
        self.directory = directory
        device = metadata.st_dev
        inode = metadata.st_ino
        self.debounce = debounce
        self.onChange = onChange
        source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: descriptor, eventMask: [.write, .rename, .delete], queue: .main
        )
        source.setEventHandler { [weak self] in
            // Atomic saves replace the file's vnode. Reopen the current files before notifying
            // the store, so their next in-place edit is still watched.
            self?.refreshFileWatches()
            self?.scheduleChange()
        }
        source.setCancelHandler { close(descriptor) }
        refreshFileWatches()
        source.resume()
    }

    /// Whether the folder at `directory` is still the one this watch opened: false once it was
    /// deleted, moved away or replaced by another folder at the same path.
    public var watchesCurrentDirectory: Bool {
        var metadata = stat()
        guard stat(directory.path(percentEncoded: false), &metadata) == 0 else { return false }
        return metadata.st_dev == device && metadata.st_ino == inode
    }

    private func refreshFileWatches() {
        let urls = (try? FileManager.default.contentsOfDirectory(
            at: directory, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]
        )) ?? []
        fileSources.withLock { sources in
            for source in sources { source.cancel() }
            sources.removeAll()
            for url in urls where url.pathExtension.lowercased() == "json" {
                // Match the loader's ordinary-file boundary: never follow a link or keep a
                // descriptor open on a directory or special file.
                let descriptor = open(url.path(percentEncoded: false), O_EVTONLY | O_NOFOLLOW)
                guard descriptor >= 0 else { continue }
                var metadata = stat()
                guard fstat(descriptor, &metadata) == 0, metadata.st_mode & S_IFMT == S_IFREG else {
                    close(descriptor)
                    continue
                }
                let fileSource = DispatchSource.makeFileSystemObjectSource(
                    fileDescriptor: descriptor, eventMask: [.write, .extend, .attrib, .rename, .delete], queue: .main
                )
                fileSource.setEventHandler { [weak self] in self?.scheduleChange() }
                fileSource.setCancelHandler { close(descriptor) }
                fileSource.resume()
                sources.append(fileSource)
            }
        }
    }

    private func scheduleChange() {
        let mine = generation.withLock { value -> Int in
            value += 1
            return value
        }
        let generation = generation, onChange = onChange
        DispatchQueue.main.asyncAfter(deadline: .now() + debounce) {
            if generation.withLock({ $0 }) == mine { onChange() }
        }
    }

    deinit {
        generation.withLock { $0 += 1 }   // drop a callback still waiting out the debounce
        source.cancel()
        fileSources.withLock { sources in
            for source in sources { source.cancel() }
        }
    }
}

/// A theme as a shareable file. With its inheritance merged in (`isSelfContained`), it loads on a
/// Mac (or in an app) that lacks the parent theme; `selfContained(_:lookup:)` guarantees that or
/// throws.
public struct LumenThemeFile: Transferable, Sendable {
    public let theme: LumenTheme

    /// Merges in the theme's parents where it can. When a parent can't be found, the file keeps its
    /// `inherits` link and `isSelfContained` is false: it loads only where that parent exists.
    ///
    /// - Parameter lookup: finds parent themes by id (built-ins and user themes); by default, the
    ///   active store's registry and themes.
    public init(_ theme: LumenTheme, lookup: (String) -> LumenTheme? = LumenThemeFile.activeStoreLookup) {
        self.theme = (try? theme.flattened(lookup: lookup)) ?? theme
    }

    private init(flattened theme: LumenTheme) {
        self.theme = theme
    }

    /// A file that loads anywhere, or `LumenThemeImportError.inheritance` when a parent can't be
    /// found (or the chain is too deep or circular).
    public static func selfContained(_ theme: LumenTheme,
                                     lookup: (String) -> LumenTheme? = LumenThemeFile.activeStoreLookup) throws -> LumenThemeFile {
        do {
            return LumenThemeFile(flattened: try theme.flattened(lookup: lookup))
        } catch {
            throw LumenThemeImportError.inheritance("\(error)")
        }
    }

    /// Whether every parent is merged in, so the file doesn't depend on another theme.
    public var isSelfContained: Bool { theme.inherits == nil }

    /// Finds a theme by id in the active store: its registry's themes (hidden ones too), then the
    /// themes it offers.
    public static func activeStoreLookup(_ id: String) -> LumenTheme? {
        let store = LumenThemeStore.active
        return store.registry.theme(id: id) ?? store.themes.first { $0.id == id }
    }

    public var fileName: String { "\(theme.name).json" }

    public func data() throws -> Data { try LumenThemeLibrary.encodeTheme(theme) }

    public static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .json) { try $0.data() }
            .suggestedFileName { $0.fileName }
    }
}
