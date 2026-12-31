import AppKit
import LumenTokens
import Observation

/// A window-local editing transaction. Draft changes are previewed without persisting selections.
@MainActor @Observable
final class LumenThemeEditorSession {
    /// The id of every draft. A theme that a person named "Draft" may have it too.
    nonisolated static let draftID = "user.draft"

    /// The theme the session started from, then the last one it saved as new.
    private(set) var base: LumenTheme
    let store: LumenThemeStore
    let editsInPlace: Bool
    var name: String {
        didSet { refreshPreview() }
    }
    /// The colors the theme sets itself: its file's, with this session's changes.
    private(set) var colors: LumenThemeColors
    private(set) var metricOverrides: LumenThemeMetrics
    private(set) var revision = 0
    private var source: Source
    @ObservationIgnored private var previewing = false
    @ObservationIgnored private var manager = UndoManager()
    /// The presses of the mouse button and keys so far, and whether the button is down: what tells one drag's changes from the next's.
    @ObservationIgnored var pointer: () -> (presses: UInt32, isDown: Bool) = {
        let count = { CGEventSource.counterForEventType(.combinedSessionState, eventType: $0) }
        return (count(.leftMouseDown) &+ count(.keyDown), NSEvent.pressedMouseButtons & 1 != 0)
    }
    /// The color and press of the undo step that a drag's next change belongs to.
    @ObservationIgnored private var drag: (key: String, presses: UInt32)?

    init(base: LumenTheme, store: LumenThemeStore, editsInPlace: Bool) {
        // An app may pass what its window shows, which can be another open editor's draft: its unsaved colors, and no file.
        let base = base.id == Self.draftID && !store.themes.contains(base) ? store.selectedTheme() : base
        self.base = base
        self.store = store
        self.editsInPlace = editsInPlace && store.userThemeFile(for: base.id) != nil
        name = self.editsInPlace ? base.name : Self.newName(basedOn: base)
        let source = (self.editsInPlace ? try? Source(fileOf: base.id, in: store) : nil) ?? Source(on: base)
        self.source = source
        colors = source.colors
        metricOverrides = source.metrics
        manager.groupsByEvent = false
    }

    private static func newName(basedOn base: LumenTheme) -> String {
        lumenLocalized(String(localized: "%@ Custom", defaultValue: "\(base.name) Custom", bundle: .module, comment: "ThemeEditorSession message; placeholders contain the related value."))
    }

    /// What the session edits: a theme file, and what it inherits.
    private struct Source {
        /// The file as it was read, or for a new theme an empty one.
        var file: LumenTheme
        /// Its parents merged into one theme in the file's color space, with nothing of the file's own.
        var inherited: LumenTheme
        /// The file's own colors and metrics.
        let colors: LumenThemeColors
        let metrics: LumenThemeMetrics

        /// A new theme on `base`, which has its own parents merged in.
        init(on base: LumenTheme) {
            (file, inherited) = (Self.emptied(base), base)
            (colors, metrics) = ([:], LumenThemeMetrics())
        }

        init(fileOf id: LumenTheme.ID, in store: LumenThemeStore) throws {
            guard let url = store.userThemeFile(for: id) else { throw LumenThemeFileGone() }
            file = try store.registry.migratingRenamedKeys(in: LumenThemeLibrary.decodeTheme(Data(contentsOf: url)))
            inherited = try Self.emptied(file).flattened(lookup: store.parentTheme)
            (colors, metrics) = (file.ownColors, file.metrics ?? LumenThemeMetrics())
        }

        private static func emptied(_ theme: LumenTheme) -> LumenTheme {
            var theme = theme
            (theme.light, theme.dark, theme.lightHighContrast, theme.darkHighContrast) = (nil, nil, nil, nil)
            theme.metrics = nil
            return theme
        }

        func draft(name: String, colors: LumenThemeColors, metrics: LumenThemeMetrics, in registry: LumenRegistry) -> LumenTheme {
            var parent = inherited
            (parent.id, parent.inherits) = ("inherited", nil)
            var theme = file.applying(from: self.colors, to: colors, in: registry)
            (theme.id, theme.name, theme.inherits) = (draftID, name, parent.id)
            theme.metrics = LumenThemeLibrary.normalizedMetrics(metrics)
            // One parent with none of its own: there's nothing to go wrong.
            return (try? theme.flattened { _ in parent }) ?? parent
        }
    }

    /// The theme as it looks with the changes so far, and as saving writes it.
    var draft: LumenTheme { source.draft(name: name, colors: colors, metrics: metricOverrides, in: store.registry) }

    var canUndo: Bool { _ = revision; return manager.canUndo }
    var canRedo: Bool { _ = revision; return manager.canRedo }

    func undo() { drag = nil; manager.undo(); revision += 1 }
    func redo() { drag = nil; manager.redo(); revision += 1 }

    func beginPreview() { previewing = true; refreshPreview() }
    func endPreview() {
        drag = nil
        manager.removeAllActions(withTarget: self)
        guard previewing else { return }
        previewing = false
        store.setEditorPreview(nil, for: ObjectIdentifier(self))
    }

    func isMetricLocked(_ key: LumenThemeMetrics.Key) -> Bool { store.registry.lockedMetrics.contains(key) }
    func isMetricOverridden(_ key: LumenThemeMetrics.Key) -> Bool { metricOverrides.keys.contains(key) }

    func setColor(_ color: LumenColor, for token: LumenToken, appearance: LumenAppearance) {
        edit(lumenLocalized(String(localized: "Change %@", defaultValue: "Change \(token.rawValue)", bundle: .module, comment: "ThemeEditorSession message; placeholders contain the related value.")),
             continuing: "\(token.rawValue) \(appearance)") { setOwn(color, token, appearance) }
    }

    /// Puts back the color `reverted(_:appearance:in:)` answers.
    func resetColor(_ token: LumenToken, appearance: LumenAppearance) {
        let own = withoutOwn(token, appearance, in: draft).own
        edit(lumenLocalized(String(localized: "Reset %@", defaultValue: "Reset \(token.rawValue)", bundle: .module, comment: "ThemeEditorSession message; placeholders contain the related value."))) {
            setOwn(own, token, appearance)
            // Back to the color the file came with: its contrast color comes back with it.
            let contrast = LumenAppearance(isDark: appearance.isDark, isHighContrast: true)
            if own != nil, colors[contrast]?[token] == nil { colors[contrast]?[token] = source.colors[contrast]?[token] }
        }
    }

    /// The color that reverting `token` in `appearance` gives, or `nil` when there's nothing to revert: the one the
    /// theme would have there without its own, from its parent or made from its other colors.
    func reverted(_ token: LumenToken, appearance: LumenAppearance, in draft: LumenTheme) -> LumenColor? {
        guard let own = colors[appearance]?[token] else { return nil }
        let shown = withoutOwn(token, appearance, in: draft).shown
        return shown.hexString == own.hexString ? nil : shown
    }

    /// The tokens a revert would change in `appearance`.
    func changedTokens(in appearance: LumenAppearance, of draft: LumenTheme) -> Set<LumenToken> {
        Set((colors[appearance] ?? [:]).keys.filter { reverted($0, appearance: appearance, in: draft) != nil })
    }

    /// `token` in `appearance` without the theme's own color. In a theme with a parent that is what the parent shows,
    /// or what the theme's other colors make. In a theme without one, a color nothing else gives would come from
    /// another theme altogether, so the color the file came with stands in for it.
    private func withoutOwn(_ token: LumenToken, _ appearance: LumenAppearance, in draft: LumenTheme) -> (own: LumenColor?, shown: LumenColor) {
        let path = LumenTheme.ownPalette(for: appearance)
        var without = draft
        without[keyPath: path]?[token] = (appearance.isHighContrast ? colors[LumenAppearance(isDark: appearance.isDark)]?[token] : nil)
            ?? source.inherited[keyPath: path]?[token]
        if source.file.inherits == nil, !without.gives(token, for: appearance, in: store.registry),
           let saved = source.colors[appearance]?[token] { return (saved, saved) }
        return (nil, without.color(token, for: appearance, in: store.registry))
    }

    /// Gives `token` a color of the theme's own in `appearance`, or takes it away. A normal color shows in the
    /// contrast look too, unless this session picked one there.
    private func setOwn(_ color: LumenColor?, _ token: LumenToken, _ appearance: LumenAppearance) {
        colors[appearance, default: [:]][token] = color
        let contrast = LumenAppearance(isDark: appearance.isDark, isHighContrast: true)
        if appearance != contrast, let saved = source.colors[contrast]?[token], colors[contrast]?[token] == saved {
            colors[contrast]?[token] = nil
        }
    }

    func setRadiusProfile(_ value: LumenThemeMetrics.RadiusProfile?) {
        guard !isMetricLocked(.radiusProfile) else { return }
        edit(lumenLocalized(String(localized: "Change radius", bundle: .module, comment: "ThemeEditorSession message; placeholders contain the related value."))) { metricOverrides.radiusProfile = value }
    }

    func setTypeScale(_ value: Double?) {
        guard !isMetricLocked(.typeScale) else { return }
        edit(lumenLocalized(String(localized: "Change type scale", bundle: .module, comment: "ThemeEditorSession message; placeholders contain the related value."))) { metricOverrides.typeScale = value }
    }

    func setSpacingScale(_ value: Double?) {
        guard !isMetricLocked(.spacingScale) else { return }
        edit(lumenLocalized(String(localized: "Change spacing scale", bundle: .module, comment: "ThemeEditorSession message; placeholders contain the related value."))) { metricOverrides.spacingScale = value }
    }

    func setMotion(_ value: LumenThemeMetrics.Motion?) {
        guard !isMetricLocked(.motion) else { return }
        edit(lumenLocalized(String(localized: "Change motion", bundle: .module, comment: "ThemeEditorSession message; placeholders contain the related value."))) { metricOverrides.motion = value }
    }

    func resetMetric(_ key: LumenThemeMetrics.Key) {
        switch key {
        case .radiusProfile: setRadiusProfile(nil)
        case .typeScale: setTypeScale(nil)
        case .spacingScale: setSpacingScale(nil)
        case .motion: setMotion(nil)
        case .depth:
            guard !isMetricLocked(.depth) else { return }
            edit(lumenLocalized(String(localized: "Reset depth", bundle: .module, comment: "ThemeEditorSession message; placeholders contain the related value."))) { metricOverrides.depth = nil }
        }
    }

    /// A failed fix never enters the undo history or changes the live preview.
    func fix(_ issue: LumenIssue) throws {
        let before = draft
        let fixed = try LumenValidator.fix(issue, in: before, registry: store.registry)
        edit(lumenLocalized(String(localized: "Fix theme issue", bundle: .module, comment: "ThemeEditorSession message; placeholders contain the related value."))) {
            var changedTokens: Set<LumenToken> = []
            // A look comes before its contrast look, which its colors show in too.
            for appearance in LumenAppearance.all {
                let path = LumenTheme.ownPalette(for: appearance)
                for (name, value) in fixed[keyPath: path]?.colors ?? [:] where before[keyPath: path]?.colors[name] != value {
                    setOwn(value, LumenToken(name), appearance)
                    changedTokens.insert(LumenToken(name))
                }
            }
            // Normal color edits intentionally cascade to contrast variants. A Fix preserves
            // the validator's candidate without materializing unrelated fallback tokens.
            let intermediate = draft
            for appearance in LumenAppearance.all where appearance.isHighContrast {
                for token in changedTokens {
                    let target = fixed.color(token, for: appearance, in: store.registry)
                    if intermediate.color(token, for: appearance, in: store.registry) != target { setOwn(target, token, appearance) }
                }
            }
            metricOverrides = metricOverrides.applying(from: before.metrics ?? LumenThemeMetrics(), to: fixed.metrics ?? LumenThemeMetrics())
        }
    }

    func save() throws {
        let errors = LumenValidator.issues(for: draft, in: store.registry).filter { $0.severity == .error }
        guard errors.isEmpty else { throw LumenThemeImportError.unreadable(errors.map(\.message).joined(separator: "; ")) }
        if editsInPlace {
            try store.updateUserTheme(base.id, colors: source.colors, to: colors, in: source.inherited.colorSpace,
                                      metrics: source.metrics, to: metricOverrides)
            // An editor that stays open goes on from the file as it is now.
            if let saved = try? Source(fileOf: base.id, in: store) {
                (source, colors, metricOverrides) = (saved, saved.colors, saved.metrics)
                revision += 1
            }
            endHistory()
        } else {
            let url = try store.saveUserTheme(name: name, inheriting: base, overrides: changes(highContrast: false),
                highContrastOverrides: changes(highContrast: true), metrics: metricOverrides)
            endHistory()
            // An editor that stays open goes on from the theme it saved.
            if let id = try? LumenThemeLibrary.decodeTheme(Data(contentsOf: url)).id,
               let saved = store.themes.first(where: { $0.id == id }) {
                base = saved
                source = Source(on: saved)
                (colors, metricOverrides) = (source.colors, source.metrics)
                // Not previewing yet: the window keeps showing the saved theme until the next change.
                let staysOpen = previewing
                previewing = false
                name = Self.newName(basedOn: saved)
                previewing = staysOpen
                revision += 1
            }
        }
    }

    /// Clears the undo history and the preview; a session that was previewing goes on doing so.
    private func endHistory() {
        let staysOpen = previewing
        endPreview()
        previewing = staysOpen
    }

    /// A new theme's colors by appearance (`true` is dark).
    private func changes(highContrast: Bool) -> [Bool: [LumenToken: LumenColor]] {
        Dictionary(uniqueKeysWithValues: colors.filter { $0.key.isHighContrast == highContrast }.map { ($0.key.isDark, $0.value) })
    }

    private struct Snapshot: Equatable, Sendable {
        let colors: LumenThemeColors
        let metrics: LumenThemeMetrics
    }
    private var snapshot: Snapshot { Snapshot(colors: colors, metrics: metricOverrides) }

    /// One undo step, except that changes with the same `key` during one press of the mouse share theirs.
    private func edit(_ title: String, continuing key: String? = nil, change: () -> Void) {
        let before = snapshot
        change()
        guard before != snapshot else { return }
        let now = pointer()
        if key == nil || drag?.key != key || drag?.presses != now.presses { register(before, title: title) }
        // The change that arrives as the button comes up still belongs to the drag, and ends it.
        if let key, now.isDown { drag = (key, now.presses) } else { drag = nil }
        revision += 1
        refreshPreview()
    }

    private func register(_ value: Snapshot, title: String) {
        let opensGroup = !manager.isUndoing && !manager.isRedoing
        if opensGroup { manager.beginUndoGrouping() }
        manager.registerUndo(withTarget: self) { target in
            MainActor.assumeIsolated {
                let inverse = target.snapshot
                target.colors = value.colors
                target.metricOverrides = value.metrics
                target.register(inverse, title: title)
                target.revision += 1
                target.refreshPreview()
            }
        }
        manager.setActionName(title)
        if opensGroup { manager.endUndoGrouping() }
    }

    private func refreshPreview() {
        if previewing { store.setEditorPreview(draft, for: ObjectIdentifier(self)) }
    }
}
