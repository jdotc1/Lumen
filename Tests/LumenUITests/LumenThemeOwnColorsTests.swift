import AppKit
import LumenTokens
import XCTest
@testable import LumenUI

/// The theme editor on a theme's own file: the colors saved in it can go back to the inherited ones, and saving
/// changes nothing but what was edited.
@MainActor
final class LumenThemeOwnColorsTests: XCTestCase {
    private struct Editor { let session: LumenThemeEditorSession, store: LumenThemeStore, url: URL }
    private let light = LumenAppearance.light, dark = LumenAppearance.dark
    private let lightContrast = LumenAppearance(isDark: false, isHighContrast: true)

    /// `source` in a themes folder, open in an editor that saves into it.
    private func open(_ source: String, registry: LumenRegistry = .core) throws -> Editor {
        let folder = try temporaryFolder()
        try write(source, "own.json", in: folder)
        let store = TestPack.store(registry: registry, folder: folder)
        let base = try XCTUnwrap(store.themes.first { $0.id == "user.own" }, "\(store.themeFileProblems)")
        return Editor(session: LumenThemeEditorSession(base: base, store: store, editsInPlace: true), store: store,
                      url: folder.appending(path: "own.json"))
    }

    private func file(_ editor: Editor) throws -> [String: Any] {
        try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: editor.url)) as? [String: Any])
    }

    private func loaded(_ editor: Editor) throws -> LumenTheme { try XCTUnwrap(editor.store.themes.first { $0.id == "user.own" }) }

    func testASavedColorGoesBackToTheInheritedOne() throws {
        let editor = try open(##"{"$schema":"./theme.schema.json","author":"me","id":"user.own","name":"Own","inherits":"lumen.standard","light":{"accent.default":"#2F6FDE","fg.secondary":"#425570"}}"##)
        let session = editor.session
        let inherited = LumenThemes.standard.color(.accent, for: light, in: .core)
        XCTAssertEqual(session.draft, { var theme = try! loaded(editor); theme.id = "user.draft"; return theme }(), "Nothing changed yet")
        XCTAssertEqual(session.changedTokens(in: light, of: session.draft), [.accent, .fgSecondary])
        XCTAssertEqual(session.changedTokens(in: dark, of: session.draft), [])
        XCTAssertEqual(session.reverted(.accent, appearance: light, in: session.draft), inherited)
        XCTAssertNil(session.reverted(.fgPrimary, appearance: light, in: session.draft), "Not one of the theme's own")

        session.resetColor(.accent, appearance: light)
        XCTAssertEqual(session.draft.color(.accent, for: light, in: .core), inherited)
        XCTAssertNil(session.reverted(.accent, appearance: light, in: session.draft))
        session.undo()
        XCTAssertEqual(session.draft.color(.accent, for: light, in: .core), "#2F6FDE")
        session.redo()
        try session.save()

        XCTAssertEqual(try file(editor)["light"] as? [String: String], ["fg.secondary": "#425570"])
        XCTAssertEqual(try loaded(editor).color(.accent, for: light, in: .core), inherited)
        XCTAssertEqual(try file(editor)["$schema"] as? String, "./theme.schema.json", "Code editors go on completing the file")
        XCTAssertEqual(try file(editor)["author"] as? String, "me")
    }

    func testEveryLooksSavedColorsCanGo() throws {
        for (name, appearance) in zip(["light", "lightHighContrast", "dark", "darkHighContrast"], LumenAppearance.all) {
            let editor = try open(##"{"id":"user.own","name":"Own","inherits":"lumen.standard","\##(name)":{"accent.default":"#2F6FDE"}}"##)
            XCTAssertEqual(editor.session.draft.color(.accent, for: appearance, in: .core), "#2F6FDE", name)
            editor.session.resetColor(.accent, appearance: appearance)
            try editor.session.save()
            XCTAssertEqual(try file(editor)[name] as? [String: String], [:], name)
            XCTAssertEqual(try loaded(editor).color(.accent, for: appearance, in: .core), LumenThemes.standard.color(.accent, for: appearance, in: .core), name)
        }
    }

    /// Every own color of every look, against the theme that a file without it gives.
    func testRevertingAnswersWhatTheFileWithoutTheColorGives() throws {
        let tokens: [LumenToken] = [.accent, .bgCanvas, .fgSecondary, .sidebarRowSelected, .borderFocus, TestPack.keyword]
        for base in TestPack.registry.builtInThemes {
            var theme = LumenTheme(id: "user.own", name: "Own", inherits: base.id, light: nil, dark: nil)
            for (step, appearance) in LumenAppearance.all.enumerated() where base.supportedAppearances.contains(appearance.isDark) {
                theme[keyPath: LumenTheme.ownPalette(for: appearance)] = LumenPalette(colors: Dictionary(uniqueKeysWithValues: tokens.map {
                    ($0.rawValue, LumenColor(red: 0.2, green: Double(step) / 5, blue: 0.6))
                }))
            }
            let source = String(decoding: try LumenThemeLibrary.encodeTheme(theme), as: UTF8.self)
            let session = try open(source, registry: TestPack.registry).session
            let draft = session.draft
            for appearance in LumenAppearance.all where base.supportedAppearances.contains(appearance.isDark) {
                for token in tokens {
                    var without = theme
                    without[keyPath: LumenTheme.ownPalette(for: appearance)]?[token] = nil
                    let expected = try without.flattened { TestPack.registry.theme(id: $0) }.color(token, for: appearance, in: TestPack.registry)
                    XCTAssertEqual(session.reverted(token, appearance: appearance, in: draft), expected, "\(base.id), \(appearance): \(token.rawValue)")
                }
            }
        }
    }

    func testAColorNothingElseGivesGoesBackToTheSavedOne() throws {
        var theme = LumenThemes.standard
        (theme.id, theme.name) = ("user.own", "Own")
        theme.lightHighContrast = [.accent: "#0A3A8A"]
        let editor = try open(String(decoding: try LumenThemeLibrary.encodeTheme(theme), as: UTF8.self))
        let session = editor.session
        let saved = theme.color(.accent, for: light, in: .core)
        XCTAssertNil(session.reverted(.accent, appearance: light, in: session.draft), "The theme stands alone: there's nothing to go back to")
        session.setColor("#2F6FDE", for: .accent, appearance: light)
        XCTAssertEqual(session.draft.color(.accent, for: lightContrast, in: .core), "#2F6FDE")
        XCTAssertEqual(session.reverted(.accent, appearance: light, in: session.draft), saved)
        session.resetColor(.accent, appearance: light)
        XCTAssertEqual(session.draft.color(.accent, for: light, in: .core), saved)
        XCTAssertEqual(session.draft.color(.accent, for: lightContrast, in: .core), "#0A3A8A", "Its contrast color comes back with it")
        // A role with a fallback has a color without its own: the one it's made from.
        session.setColor("#2F6FDE", for: .borderFocus, appearance: light)
        let without = try XCTUnwrap(session.reverted(.borderFocus, appearance: light, in: session.draft))
        session.resetColor(.borderFocus, appearance: light)
        XCTAssertEqual(session.draft.color(.borderFocus, for: light, in: .core), without)
    }

    func testAColorThatShowsNothingElseHasNothingToRevert() throws {
        let same = LumenThemes.standard.color(.accent, for: light, in: .core).hexString
        let session = try open(##"{"id":"user.own","name":"Own","inherits":"lumen.standard","light":{"accent.default":"\##(same)"}}"##).session
        XCTAssertNil(session.reverted(.accent, appearance: light, in: session.draft))
        XCTAssertEqual(session.changedTokens(in: light, of: session.draft), [])
    }

    func testANormalColorShowsInTheContrastLookUnlessOneWasPickedThere() throws {
        let source = ##"{"id":"user.own","name":"Own","inherits":"lumen.standard","light":{"accent.default":"#2F6FDE"},"lightHighContrast":{"accent.default":"#0A3A8A"}}"##
        let editor = try open(source)
        editor.session.setColor("#2A5FC4", for: .accent, appearance: light)
        XCTAssertEqual(editor.session.draft.color(.accent, for: lightContrast, in: .core), "#2A5FC4")
        editor.session.undo()
        XCTAssertEqual(editor.session.draft.color(.accent, for: lightContrast, in: .core), "#0A3A8A")
        editor.session.redo()
        editor.session.setColor("#0B3070", for: .accent, appearance: lightContrast)
        editor.session.setColor("#2B60C5", for: .accent, appearance: light)
        XCTAssertEqual(editor.session.draft.color(.accent, for: lightContrast, in: .core), "#0B3070")
        try editor.session.save()
        XCTAssertEqual(try file(editor)["light"] as? [String: String], ["accent.default": "#2B60C5"])
        XCTAssertEqual(try file(editor)["lightHighContrast"] as? [String: String], ["accent.default": "#0B3070"])
    }

    /// Somebody may have the same file open in a code editor.
    func testSavingTouchesOnlyWhatTheSessionChanged() throws {
        let editor = try open(##"{"id":"user.own","name":"Own","inherits":"lumen.standard","light":{"accent.default":"#2F6FDE","fg.secondary":"#425570"},"metrics":{"typeScale":1.1}}"##)
        try write(##"{"id":"user.own","name":"Own","inherits":"lumen.standard","notes":["later"],"light":{"accent.default":"#2F6FDE","fg.secondary":"#3A4A60","fg.primary":"#101820"},"dark":{},"metrics":{"typeScale":1.1,"spacingScale":1.2,"later":1}}"##,
                  "own.json", in: editor.url.deletingLastPathComponent())
        editor.session.setColor("#2A5FC4", for: .accent, appearance: light)
        editor.session.setMotion(.reduced)
        editor.session.setTypeScale(nil)
        try editor.session.save()
        let saved = try file(editor)
        XCTAssertEqual(saved["light"] as? [String: String], ["accent.default": "#2A5FC4", "fg.secondary": "#3A4A60", "fg.primary": "#101820"])
        XCTAssertEqual(saved["notes"] as? [String], ["later"])
        XCTAssertNotNil(saved["dark"])
        XCTAssertEqual(saved["metrics"] as? NSDictionary, ["spacingScale": 1.2, "motion": "reduced", "later": 1])
        // The editor goes on from what the file says now.
        XCTAssertEqual(editor.session.draft.color(.fgSecondary, for: light, in: .core), "#3A4A60")
        XCTAssertEqual(editor.session.draft.metrics?.spacingScale, 1.2)
    }

    func testAColorUnderItsOldNameDoesntComeBack() throws {
        let registry = LumenRegistry(packs: [.core, LumenPack(id: "test.renamed", renamedKeys: ["accent.old": .accent])])
        let source = ##"{"id":"user.own","name":"Own","inherits":"lumen.standard","light":{"accent.old":"#2F6FDE","fg.secondary":"#425570"}}"##
        let inherited = LumenThemes.standard.color(.accent, for: light, in: registry)
        for reset in [true, false] {
            let editor = try open(source, registry: registry)
            XCTAssertEqual(editor.session.draft.color(.accent, for: light, in: registry), "#2F6FDE")
            if reset { editor.session.resetColor(.accent, appearance: light) }
            else { editor.session.setColor("#2A5FC4", for: .accent, appearance: light) }
            try editor.session.save()
            XCTAssertEqual(try file(editor)["light"] as? [String: String],
                           reset ? ["fg.secondary": "#425570"] : ["accent.default": "#2A5FC4", "fg.secondary": "#425570"])
            XCTAssertEqual(try loaded(editor).color(.accent, for: light, in: registry), reset ? inherited : "#2A5FC4")
        }
    }

    func testAColorKeepsItsLookWhenTheFilesColorSpaceChanged() throws {
        let source = ##"{"id":"user.own","name":"Own","inherits":"lumen.standard","light":{"accent.default":"#2F6FDE"}}"##
        let editor = try open(source)
        try write(source.replacingOccurrences(of: #""name""#, with: #""colorSpace":"display-p3","name""#), "own.json", in: editor.url.deletingLastPathComponent())
        let picked: LumenColor = "#B3261E"
        editor.session.setColor(picked, for: .accent, appearance: light)
        try editor.session.save()
        let theme = try loaded(editor)
        XCTAssertEqual(theme.colorSpace, .displayP3)
        let drawn = theme.nsColor(.accent, for: light, in: .core)
        let shown = try XCTUnwrap(LumenColor(hex: hex(drawn, in: .aqua)))
        for (a, b) in [(shown.red, picked.red), (shown.green, picked.green), (shown.blue, picked.blue)] {
            XCTAssertEqual(a, b, accuracy: 1.01 / 255, "The color that was picked, whatever its digits in the file: \(shown.hexString)")
        }
        XCTAssertNotEqual((try file(editor)["light"] as? [String: String])?["accent.default"], picked.hexString)
    }

    func testAnEditorThatStaysOpenGoesOnFromTheSavedTheme() throws {
        let editor = try open(##"{"id":"user.own","name":"Own","inherits":"lumen.standard","light":{"accent.default":"#2F6FDE"}}"##)
        let store = editor.store, session = editor.session
        store.select("user.own")
        session.beginPreview()
        session.setColor("#2A5FC4", for: .accent, appearance: light)
        XCTAssertEqual(store.theme().id, "user.draft")
        try session.save()
        XCTAssertEqual(store.theme().id, "user.own", "The saved theme shows")
        XCTAssertFalse(session.canUndo)
        XCTAssertEqual(session.changedTokens(in: light, of: session.draft), [.accent])
        session.setColor("#B3261E", for: .accent, appearance: light)
        XCTAssertEqual(store.resolvedColor(.accent, for: light), "#B3261E", "The next edit is previewed again")
        session.undo()
        XCTAssertEqual(session.draft.color(.accent, for: light, in: .core), "#2A5FC4")
        session.endPreview()
        XCTAssertEqual(store.theme().id, "user.own")
    }

    func testAFileThatCantBeReadIsEditedByWhatTheSessionChanges() throws {
        let source = ##"{"id":"user.own","name":"Own","inherits":"lumen.standard","light":{"accent.default":"#2F6FDE","fg.secondary":"#425570"}}"##
        let folder = try temporaryFolder()
        try write(source, "own.json", in: folder)
        let store = TestPack.store(registry: .core, folder: folder)
        let base = try XCTUnwrap(store.themes.first { $0.id == "user.own" })
        try write("{", "own.json", in: folder)
        let session = LumenThemeEditorSession(base: base, store: store, editsInPlace: true)
        XCTAssertEqual(session.draft.color(.accent, for: light, in: .core), "#2F6FDE")
        XCTAssertEqual(session.changedTokens(in: light, of: session.draft), [])
        session.setColor("#2A5FC4", for: .accent, appearance: light)
        XCTAssertThrowsError(try session.save())
        XCTAssertEqual(try String(contentsOf: folder.appending(path: "own.json"), encoding: .utf8), "{")
        // Once the file can be read again, only the session's change goes into it.
        try write(source, "own.json", in: folder)
        store.reloadUserThemes()
        try session.save()
        let saved = try JSONSerialization.jsonObject(with: Data(contentsOf: folder.appending(path: "own.json"))) as? [String: Any]
        XCTAssertEqual(saved?["light"] as? [String: String], ["accent.default": "#2A5FC4", "fg.secondary": "#425570"])
    }

    // MARK: Several editors

    func testEachEditorKeepsItsOwnPreview() {
        let store = TestPack.store(registry: .core)
        let selected = store.theme()
        let first = LumenThemeEditorSession(base: LumenThemes.standard, store: store, editsInPlace: false)
        let second = LumenThemeEditorSession(base: LumenThemes.midnight, store: store, editsInPlace: false)
        first.name = "First"; second.name = "Second"
        first.beginPreview()
        second.beginPreview()
        XCTAssertEqual(store.theme().name, "Second", "The one opened last")
        first.setColor("#2F6FDE", for: .accent, appearance: light)
        XCTAssertEqual(store.theme().name, "First", "The one edited last")
        second.setTypeScale(1.2)
        XCTAssertEqual(store.theme().name, "Second")
        second.endPreview()
        XCTAssertEqual(store.theme().name, "First", "Closing one leaves the other's preview")
        XCTAssertEqual(store.resolvedColor(.accent, for: light), "#2F6FDE")
        second.endPreview()
        XCTAssertEqual(store.theme().name, "First")
        first.endPreview()
        XCTAssertEqual(store.theme(), selected)
    }

    func testAPreviewIsNotTheSelectedTheme() {
        let store = TestPack.store(registry: .core)
        store.select(LumenThemes.midnightID)
        let session = LumenThemeEditorSession(base: LumenThemes.contrast, store: store, editsInPlace: false)
        session.beginPreview()
        XCTAssertEqual(store.theme().id, "user.draft")
        XCTAssertEqual(store.selectedTheme().id, LumenThemes.midnightID, "What the gallery marks, customizes and duplicates")
        session.endPreview()
    }

    /// An app may open an editor on what its window shows. Another editor's draft is unsaved colors that belong to no file.
    func testAnEditorOpenedOnAnothersDraftStartsFromTheSelectedTheme() throws {
        let store = TestPack.store(registry: .core, folder: try temporaryFolder())
        store.select(LumenThemes.midnightID)
        let first = LumenThemeEditorSession(base: LumenThemes.contrast, store: store, editsInPlace: false)
        first.beginPreview()
        defer { first.endPreview() }
        XCTAssertEqual(store.theme().id, "user.draft")
        let second = LumenThemeEditorSession(base: store.theme(), store: store, editsInPlace: false)
        XCTAssertEqual(second.base.id, LumenThemes.midnightID)
        second.setColor("#7FD1FF", for: .accent, appearance: dark)
        try second.save()
        XCTAssertEqual(store.selectedTheme().color(.accent, for: dark, in: .core), "#7FD1FF")
    }

    func testAThemeNamedDraftIsStillTheOneBeingEdited() throws {
        let store = TestPack.store(registry: .core, folder: try temporaryFolder())
        try store.saveUserTheme(name: "Draft", inheriting: LumenThemes.standard, overrides: [true: [.accent: "#7FD1FF"]])
        let own = try XCTUnwrap(store.themes.first { $0.name == "Draft" })
        XCTAssertEqual(own.id, "user.draft", "The case this is for")
        store.select(LumenThemes.midnightID)
        let session = LumenThemeEditorSession(base: own, store: store, editsInPlace: true)
        XCTAssertTrue(session.editsInPlace)
        XCTAssertEqual(session.base, own)
        XCTAssertEqual(session.draft.color(.accent, for: dark, in: .core), "#7FD1FF")
    }

    // MARK: The library

    func testAThemeWhoseFileIsGoneSaysSo() throws {
        let editor = try open(##"{"id":"user.own","name":"Own","inherits":"lumen.standard","light":{"accent.default":"#2F6FDE"}}"##)
        try FileManager.default.removeItem(at: editor.url)
        editor.store.reloadUserThemes()
        editor.session.setColor("#2A5FC4", for: .accent, appearance: light)
        for change in [{ try editor.session.save() }, { try editor.store.renameUserTheme("user.own", to: "New") },
                       { try editor.store.moveUserThemeToTrash("user.own") { _ in XCTFail("There's no file to move") } }] {
            XCTAssertThrowsError(try change()) {
                XCTAssertTrue($0 is LumenThemeFileGone, "\($0)")
                XCTAssertEqual($0.localizedDescription, "The theme’s file is gone or no longer loads, so it can’t be changed.")
            }
        }
        XCTAssertThrowsError(try editor.store.renameUserTheme(LumenThemes.midnightID, to: "New")) {
            XCTAssertEqual($0 as? LumenThemeImportError, .builtIn)
        }
    }

    func testEveryWriterKeepsWhatLumenDoesntKnow() throws {
        let source = ##"{"$schema":"./theme.schema.json","author":{"name":"me"},"id":"user.own","name":"Own","inherits":"lumen.standard","light":{"accent.default":"#2F6FDE"},"metrics":{"later":1}}"##
        let editor = try open(source)
        let store = editor.store, folder = editor.url.deletingLastPathComponent()
        func check(_ data: Data, _ writer: String) throws {
            let file = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
            XCTAssertEqual(file["$schema"] as? String, "./theme.schema.json", writer)
            XCTAssertEqual(file["author"] as? [String: String], ["name": "me"], writer)
            XCTAssertEqual((file["metrics"] as? [String: Any])?["later"] as? Int, 1, writer)
        }
        try store.renameUserTheme("user.own", to: "Renamed")
        try check(Data(contentsOf: editor.url), "rename")
        try store.updateUserTheme("user.own", overrides: [false: [.accent: "#2A5FC4"]])
        try check(Data(contentsOf: editor.url), "update")
        let theme = try loaded(editor)
        try check(Data(contentsOf: store.duplicate(theme)), "duplicate")
        try check(Data(contentsOf: store.saveUserTheme(name: "Copy", inheriting: theme, overrides: [true: [.accent: "#7FD1FF"]],
                                                       highContrastOverrides: [:], metrics: nil)), "save as a new theme")
        try check(LumenThemeFile(theme) { store.parentTheme($0) }.data(), "share")
        let elsewhere = try temporaryFolder()
        try write(source.replacingOccurrences(of: "user.own", with: "user.other"), "other.json", in: elsewhere)
        let imported = try store.importTheme(from: elsewhere.appending(path: "other.json"))
        try check(Data(contentsOf: XCTUnwrap(store.userThemeFile(for: imported.id))), "import")
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path).count, 4)
    }
}
