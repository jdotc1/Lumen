import AppKit
import SwiftUI

// Glyph packs: a family of glyphs listed in a manifest (`glyphs.json`) whose symbol images sit in the
// same bundle's asset catalog. Docs/reference/glyph-packs.md has the format and a full example.

/// Why a glyph manifest didn't register. When `LumenGlyph.register(bundle:manifest:)` throws one,
/// nothing from that manifest is registered.
public enum LumenGlyphPackError: Error, LocalizedError, Equatable {
    case manifestMissing(String)
    case unreadable(String)
    case unsupportedVersion(Int)
    /// The position, from 1, of the glyph whose id is empty.
    case emptyID(position: Int)
    case invalidID(String)
    case duplicateID(String)
    case builtInID(String)
    /// The id belongs to a glyph from another manifest, or one registered in code.
    case alreadyRegistered(String)
    case missingSymbol(id: String, symbol: String)
    case invalidRoleSizes(id: String, role: String)

    public var errorDescription: String? {
        switch self {
        case .manifestMissing(let file): lumenLocalized(String(localized: "The glyph manifest %@ isn’t in the bundle.", defaultValue: "The glyph manifest \(file) isn’t in the bundle.", bundle: .module, comment: "GlyphPack error; placeholders contain the related value."))
        case .unreadable(let reason): lumenLocalized(String(localized: "The glyph manifest can’t be read: %@", defaultValue: "The glyph manifest can’t be read: \(reason)", bundle: .module, comment: "GlyphPack error; placeholders contain the related value."))
        case .unsupportedVersion(let version): lumenLocalized(String(localized: "Glyph manifest version %lld isn’t supported; this version reads version 1.", defaultValue: "Glyph manifest version \(version) isn’t supported; this version reads version 1.", bundle: .module, comment: "GlyphPack error; placeholders contain the related value."))
        case .emptyID(let position): lumenLocalized(String(localized: "Glyph %lld in the manifest has an empty id.", defaultValue: "Glyph \(position) in the manifest has an empty id.", bundle: .module, comment: "GlyphPack error; placeholders contain the related value."))
        case .invalidID(let id): lumenLocalized(String(localized: "The glyph id “%@” isn’t valid: use letters, digits, “.”, “-” and “_”, without a leading or trailing dot or a “lumen.” prefix.", defaultValue: "The glyph id “\(id)” isn’t valid: use letters, digits, “.”, “-” and “_”, without a leading or trailing dot or a “lumen.” prefix.", bundle: .module, comment: "GlyphPack error; placeholders contain the related value."))
        case .duplicateID(let id): lumenLocalized(String(localized: "The glyph id “%@” appears more than once in the manifest.", defaultValue: "The glyph id “\(id)” appears more than once in the manifest.", bundle: .module, comment: "GlyphPack error; placeholders contain the related value."))
        case .builtInID(let id): lumenLocalized(String(localized: "The glyph id “%@” belongs to a built-in glyph.", defaultValue: "The glyph id “\(id)” belongs to a built-in glyph.", bundle: .module, comment: "GlyphPack error; placeholders contain the related value."))
        case .alreadyRegistered(let id): lumenLocalized(String(localized: "The glyph id “%@” is already registered from another source.", defaultValue: "The glyph id “\(id)” is already registered from another source.", bundle: .module, comment: "GlyphPack error; placeholders contain the related value."))
        case .missingSymbol(let id, let symbol): lumenLocalized(String(localized: "Glyph “%1$@” names the symbol “%2$@”, which isn’t in the bundle’s asset catalog.", defaultValue: "Glyph “\(id)” names the symbol “\(symbol)”, which isn’t in the bundle’s asset catalog.", bundle: .module, comment: "GlyphPack error; placeholders contain the related value."))
        case .invalidRoleSizes(let id, let role): lumenLocalized(String(localized: "Glyph “%1$@” has a bad role size for “%2$@”: use inline, control or section, with a size above zero and at most 1024.", defaultValue: "Glyph “\(id)” has a bad role size for “\(role)”: use inline, control or section, with a size above zero and at most 1024.", bundle: .module, comment: "GlyphPack error; placeholders contain the related value."))
        }
    }
}

public extension LumenGlyph {
    /// Registers a family of glyphs from a manifest and the symbol images in `bundle`'s asset catalog.
    /// The glyphs then work by `symbolName` wherever Lumen takes a `systemImage`.
    ///
    /// All or nothing: on any error nothing is registered. Registering the same manifest again is
    /// harmless. A later `register(_:)` in code still replaces a glyph by id; the manifest then no
    /// longer registers again and throws `alreadyRegistered`.
    ///
    /// - Parameters:
    ///   - bundle: holds the manifest and the asset catalog.
    ///   - manifest: the manifest's file name.
    /// - Returns: the glyphs, in the manifest's order.
    @discardableResult
    static func register(bundle: Bundle, manifest: String = "glyphs.json") throws -> [LumenGlyph] {
        guard let url = bundle.url(forResource: manifest, withExtension: nil) else {
            throw LumenGlyphPackError.manifestMissing(manifest)
        }
        let glyphs = try LumenGlyphManifest.glyphs(at: url, in: bundle)
        let source = url.standardizedFileURL.resolvingSymlinksInPath()
        // One lock for the last check and the insert, so contending manifests can't both get in.
        try registered.withLock { table in
            for glyph in glyphs {
                if let existing = table[glyph.symbolName], existing.source != source {
                    throw LumenGlyphPackError.alreadyRegistered(glyph.id)
                }
            }
            for glyph in glyphs { table[glyph.symbolName] = Registration(glyph: glyph, source: source) }
        }
        return glyphs
    }
}

extension LumenGlyph {
    /// For tests: removes registered glyphs by name.
    static func unregister(_ names: some Sequence<String>) {
        let names = Array(names)
        registered.withLock { table in
            for name in names { table[name] = nil }
        }
    }
}

/// The manifest file, decoded and checked. Keys it doesn't list are ignored.
private struct LumenGlyphManifest: Decodable {
    struct Version: Decodable { let version: Int }
    struct Glyph: Decodable {
        let id, title, family, symbol: String
        let fillSymbol: String?
        let roleSizes: [String: Double]?
    }
    let glyphs: [Glyph]
    /// In points. Far above any tile; a larger value is a mistake in the manifest.
    static let maximumRoleSize = 1024.0

    static func glyphs(at url: URL, in bundle: Bundle) throws -> [LumenGlyph] {
        let manifest: LumenGlyphManifest
        do {
            let data = try Data(contentsOf: url)
            // The version first: a later one may change everything else.
            let version = try JSONDecoder().decode(Version.self, from: data).version
            guard version == 1 else { throw LumenGlyphPackError.unsupportedVersion(version) }
            manifest = try JSONDecoder().decode(Self.self, from: data)
        } catch let error as LumenGlyphPackError {
            throw error
        } catch {
            throw LumenGlyphPackError.unreadable(reason(error))
        }
        var seen: Set<String> = []
        return try manifest.glyphs.enumerated().map { index, entry in
            let id = entry.id
            guard !id.isEmpty else { throw LumenGlyphPackError.emptyID(position: index + 1) }
            guard isValid(id) else { throw LumenGlyphPackError.invalidID(id) }
            guard seen.insert(id).inserted else { throw LumenGlyphPackError.duplicateID(id) }
            guard LumenGlyph.builtInsByName["lumen.\(id)"] == nil else { throw LumenGlyphPackError.builtInID(id) }
            var roleSizes: [LumenIconRole: CGFloat] = [:]
            for (name, size) in (entry.roleSizes ?? [:]).sorted(by: { $0.key < $1.key }) {
                let roles: [String: LumenIconRole] = ["inline": .inline, "control": .control, "section": .section]
                guard let role = roles[name], size > 0, size <= maximumRoleSize else { throw LumenGlyphPackError.invalidRoleSizes(id: id, role: name) }
                roleSizes[role] = size
            }
            for symbol in [entry.symbol, entry.fillSymbol].compactMap(\.self) {
                guard NSImage(symbolName: symbol, bundle: bundle, variableValue: 1) != nil else {
                    throw LumenGlyphPackError.missingSymbol(id: id, symbol: symbol)
                }
            }
            return LumenGlyph(id: id, title: entry.title, family: entry.family,
                              asset: .init(bundle: bundle, symbol: entry.symbol, fillSymbol: entry.fillSymbol, roleSizes: roleSizes))
        }
    }

    private static func isValid(_ id: String) -> Bool {
        id.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || "._-".contains($0)) }
            && !id.hasPrefix(".") && !id.hasSuffix(".") && !id.hasPrefix("lumen.")
    }

    /// Where the JSON went wrong, as the decoder tells it.
    private static func reason(_ error: any Error) -> String {
        guard let error = error as? DecodingError else { return error.localizedDescription }
        let context: DecodingError.Context
        var path: [any CodingKey] = []
        switch error {
        case .typeMismatch(_, let found), .valueNotFound(_, let found), .dataCorrupted(let found): context = found
        case .keyNotFound(let key, let found): context = found; path = [key]
        @unknown default: return error.localizedDescription
        }
        let place = (context.codingPath + path).map { $0.intValue.map { "[\($0)]" } ?? $0.stringValue }.joined(separator: ".")
        return place.isEmpty ? context.debugDescription : "\(place): \(context.debugDescription)"
    }
}
