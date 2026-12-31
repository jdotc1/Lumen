import AppKit
import LumenTokens
import SwiftUI

/// The editor body. `LumenThemeEditor` resolves a store and keys this view on it.
struct LumenThemeEditorContent: View {
    let store: LumenThemeStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics

    @Environment(\.lumenThemeEditorInspectorWidth) private var inspectorWidth

    @State private var session: LumenThemeEditorSession
    @State private var selectedTab = "Colors"
    @State private var editingHighContrast = false
    /// The look picked in the editor, or the window's when the editor opened.
    @State private var pickedDark: Bool?
    @Environment(\.colorScheme) private var colorScheme
    @State private var saveError: String?
    @State private var filter = ""
    @State private var changedOnly = false
    /// The validator's issues for the overrides as they last rested; `nil` until the first run.
    @State private var validated: [LumenIssue]?

    init(base: LumenTheme, store: LumenThemeStore, editsInPlace: Bool) {
        self.store = store
        _session = State(initialValue: LumenThemeEditorSession(base: base, store: store, editsInPlace: editsInPlace))
    }

    // The session's own: what an app passes can change while the editor is open.
    private var base: LumenTheme { session.base }
    /// Saving writes into `base`'s own file (a user theme) rather than a new theme.
    private var editsInPlace: Bool { session.editsInPlace }

    private var editingDark: Bool { base.forcedAppearanceIsDark ?? pickedDark ?? (colorScheme == .dark) }

    private var registry: LumenRegistry { store.registry }

    /// The theme being edited: the base plus the overrides, as a flattened theme.
    var draft: LumenTheme {
        session.draft
    }

    private var appearance: LumenAppearance { LumenAppearance(isDark: editingDark, isHighContrast: editingHighContrast) }

    /// The registry's groups after the filter field and "Changed only": a case-insensitive match
    /// on the token name or its group title. Empty groups are dropped; order is kept.
    nonisolated static func groups(in registry: LumenRegistry, matching query: String,
                              within changed: Set<LumenToken>? = nil) -> [(title: String, tokens: [LumenToken])] {
        let needle = query.trimmingCharacters(in: .whitespaces).lowercased()
        return registry.groups.compactMap { group in
            let titleMatches = !needle.isEmpty && group.title.lowercased().contains(needle)
            let kept = group.tokens.filter { token in
                (changed?.contains(token) ?? true)
                    && (needle.isEmpty || titleMatches || token.rawValue.lowercased().contains(needle))
            }
            return kept.isEmpty ? nil : (group.title, kept)
        }
    }

    /// Whether the editor offers an opacity slider for `token`: the tint roles (hover and selection
    /// fills) and component roles, which may be tints; the validator measures them composited over
    /// the canvas. Foregrounds (anything with contrast requirements, components included) and the
    /// grounds themselves (canvas, window, sidebar, elevated, inset) stay opaque.
    nonisolated static func supportsOpacity(_ token: LumenToken, in registry: LumenRegistry) -> Bool {
        let spec = registry.spec(for: token)
        guard !(spec?.isForeground ?? false) else { return false }
        return tintRoles.contains(token) || (spec?.isComponent ?? false)
    }

    nonisolated static let tintRoles: Set<LumenToken> = [.bgHover, .bgSelected, .bgSelectedInactive]

    /// How long the overrides rest before the validator runs again: a color-well drag changes them
    /// on every tick, and the full validator per tick made dragging stutter.
    static let validationDelay: Duration = .milliseconds(120)

    public var body: some View {
        let draft = draft
        let growth = max(1, metrics.layout.controlHeight / LumenMetrics.standard.layout.controlHeight)
        let width = inspectorWidth ?? (min: 220 * growth, ideal: 320 * growth, max: CGFloat.infinity)
        // The last validation: rows, the checks list and Save all read it. It follows the overrides
        // once they rest; typing in the filter or toggling "Changed only" doesn't validate at all.
        let issues = validated ?? LumenValidator.issues(for: draft, in: registry)
        VStack(spacing: 0) {
            header
            Divider()
            HSplitView {
                VStack(spacing: 0) {
                    LumenModeSwitcher(selection: $selectedTab, options: ["Colors", "Metrics"], style: .pill, title: { $0 == "Colors" ? lumenLocalized(String(localized: "Colors", bundle: .module, comment: "Theme editor tab.")) : lumenLocalized(String(localized: "Metrics", bundle: .module, comment: "Theme editor tab.")) })
                        .lumenModeSwitcherPlacement(.content)
                        .padding(metrics.spacing.s5)
                    if selectedTab == "Metrics" {
                        LumenThemeMetricControls(session: session)
                    } else {
                        tokenList(draft: draft, issues: issues)
                    }
                }
                .frame(minWidth: 360)
                VStack(alignment: .leading, spacing: metrics.spacing.s6) {
                    LumenThemeMiniature(theme: draft, registry: registry, appearance: appearance)
                        .clipShape(.rect(cornerRadius: metrics.radius.md))
                        .overlay { RoundedRectangle(cornerRadius: metrics.radius.md).strokeBorder(palette[.borderSubtle]) }
                    ScrollView { validation(issues).lumenColumnContent("theme editor findings") }
                    Spacer(minLength: 0)
                }
                .padding(metrics.spacing.s6)
                .frame(minWidth: width.min, idealWidth: width.ideal, maxWidth: width.max)
            }
            Divider()
            footer(issues)
        }
        .frame(minWidth: 720, minHeight: 560)
        .accessibilityIdentifier("lumen.theme.editor-sheet")
        .onAppear {
            // Fixed now: the window may change its look while the editor is open, and the colors being edited must not.
            pickedDark = pickedDark ?? (colorScheme == .dark)
            session.beginPreview()
        }
        .onDisappear { session.endPreview() }
        .task(id: session.revision) {
            if validated != nil {
                try? await Task.sleep(for: Self.validationDelay)
                guard !Task.isCancelled else { return }
            }
            validated = LumenValidator.issues(for: self.draft, in: registry)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: metrics.spacing.s3) {
            HStack(spacing: metrics.spacing.s5) {
                TextField(lumenLocalized(String(localized: "Theme name", bundle: .module, comment: "ThemeEditor control text.")), text: Binding(get: { session.name }, set: { session.name = $0 }))
                    .lumenFieldStyle(.bordered)
                    .frame(maxWidth: 260)
                    .disabled(editsInPlace)
                Text(editsInPlace ? lumenLocalized(String(localized: "Editing %@", defaultValue: "Editing \(base.name)", bundle: .module, comment: "ThemeEditor message; placeholders contain the related value.")) : lumenLocalized(String(localized: "Based on %@", defaultValue: "Based on \(base.name)", bundle: .module, comment: "ThemeEditor message; placeholders contain the related value.")))
                    .font(metrics.typography.caption)
                    .foregroundStyle(palette[.fgTertiary])
                    .lumenWrapsWithoutTruncating()
                Spacer()
            }
            HStack(spacing: metrics.spacing.s5) {
                Text(lumenLocalized(String(localized: "Appearance", bundle: .module, comment: "ThemeEditor control text."))).font(metrics.typography.caption).foregroundStyle(palette[.fgSecondary])
                if base.forcedAppearanceIsDark == nil {
                    LumenModeSwitcher(selection: Binding(get: { editingDark }, set: { pickedDark = $0 }), options: [false, true], style: .pill,
                                      title: { $0 ? lumenLocalized(String(localized: "Dark", bundle: .module, comment: "ThemeEditor display text.")) : lumenLocalized(String(localized: "Light", bundle: .module, comment: "ThemeEditor display text.")) })
                        .lumenModeSwitcherPlacement(.content)
                        .accessibilityLabel(lumenLocalized(String(localized: "Appearance", bundle: .module, comment: "ThemeEditor control text.")))
                }
                Toggle(lumenLocalized(String(localized: "Increase Contrast", bundle: .module, comment: "ThemeEditor control text.")), isOn: $editingHighContrast)
                    .toggleStyle(.lumenCheckbox)
                Spacer()
            }
        }
        .padding(metrics.spacing.s5)
    }

    private func tokenList(draft: LumenTheme, issues: [LumenIssue]) -> some View {
        let changed = changedOnly ? session.changedTokens(in: appearance, of: draft) : nil
        let shown = Self.groups(in: registry, matching: filter, within: changed)
        return VStack(spacing: 0) {
            HStack(spacing: metrics.spacing.s4) {
                TextField(lumenLocalized(String(localized: "Filter colors", bundle: .module, comment: "ThemeEditor control text.")), text: $filter, prompt: Text(lumenLocalized(String(localized: "Filter colors, e.g. sidebar or accent", bundle: .module, comment: "ThemeEditor control text."))))
                    .lumenFieldStyle(.bordered)
                    .accessibilityIdentifier("lumen.theme.editor.filter")
                Toggle(lumenLocalized(String(localized: "Changed only", bundle: .module, comment: "ThemeEditor control text.")), isOn: $changedOnly)
                    .toggleStyle(.lumenCheckbox)
                    .fixedSize()
            }
            .padding(.horizontal, metrics.spacing.s5)
            .padding(.vertical, metrics.spacing.s3)
            if shown.isEmpty {
                LumenEmptyState(systemImage: "paintpalette", title: lumenLocalized(String(localized: "No matching colors", bundle: .module, comment: "ThemeEditor display text.")),
                                message: changedOnly ? lumenLocalized(String(localized: "You haven’t changed any colors that match.", bundle: .module, comment: "ThemeEditor display text.")) : lumenLocalized(String(localized: "No color name matches the filter.", bundle: .module, comment: "ThemeEditor display text.")),
                                link: LumenAction(lumenLocalized(String(localized: "Clear filter", bundle: .module, comment: "ThemeEditor display text."))) {
                    filter = ""
                    changedOnly = false
                })
            } else {
                List {
                    ForEach(shown, id: \.title) { group in
                        Section(group.title) {
                            ForEach(group.tokens, id: \.self) { token in
                                row(for: token, draft: draft, issues: issues)
                            }
                        }
                    }
                }
                .listStyle(.inset)
            }
        }
    }

    private func row(for token: LumenToken, draft: LumenTheme, issues: [LumenIssue]) -> some View {
        let reverted = session.reverted(token, appearance: appearance, in: draft)
        let binding = Binding<Color>(
            get: { Color(nsColor: draft.nsColor(token, for: appearance, in: registry)) },
            set: { newValue in
                // Store components in the theme's own color space: a Display P3 theme reads its hex
                // values as P3, so sRGB components would shift every picked color.
                guard let picked = LumenColor(NSColor(newValue), in: draft.colorSpace) else { return }
                session.setColor(picked, for: token, appearance: appearance)
            }
        )
        // This appearance's issues for the token, Increase Contrast's included.
        let rowIssues = issues.filter { $0.token == token && $0.appearance.isDark == editingDark }
        return HStack(spacing: metrics.spacing.s4) {
            LumenThemeColorControl(name: token.rawValue, selection: binding,
                                   supportsOpacity: Self.supportsOpacity(token, in: registry),
                                   value: draft.color(token, for: appearance, in: registry).hexString,
                                   isOverridden: reverted != nil)
                .help(registry.spec(for: token)?.summary ?? "")
            if let reverted {
                Button(lumenLocalized(String(localized: "Revert %@", defaultValue: "Revert \(token.rawValue)", bundle: .module, comment: "ThemeEditor control text.")), systemImage: "arrow.uturn.backward") {
                    session.resetColor(token, appearance: appearance)
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.lumenPanelIcon)
                .lumenIconOnlyControl(lumenLocalized(String(localized: "Revert %@", defaultValue: "Revert \(token.rawValue)", bundle: .module, comment: "ThemeEditor control text.")))
                .help(lumenLocalized(String(localized: "Revert to %@", defaultValue: "Revert to \(reverted.hexString)", bundle: .module, comment: "ThemeEditor tooltip; the placeholder is a color such as #2F6FDE.")))
            }
            if !rowIssues.isEmpty {
                LumenSymbol("exclamationmark.triangle.fill")
                    .foregroundStyle(palette[rowIssues.contains { $0.severity == .error } ? .statusDanger : .statusWarning])
                    .help(rowIssues.map(\.message).joined(separator: "\n"))
                    .accessibilityLabel(rowIssues.map(\.message).joined(separator: ". "))
            }
        }
    }

    /// Every issue, the appearance being edited first; issues elsewhere name their appearance. Save
    /// waits on errors anywhere, so the list shows them all.
    private func validation(_ issues: [LumenIssue]) -> some View {
        VStack(alignment: .leading, spacing: metrics.spacing.s3) {
            LumenSectionHeader(lumenLocalized(String(localized: "Checks", bundle: .module, comment: "ThemeEditor control text.")))
            let current = issues.filter { $0.appearance == appearance }
                + issues.filter { $0.appearance != appearance }.sorted { $0.severity == .error && $1.severity != .error }
            if current.isEmpty {
                Label(lumenLocalized(String(localized: "Meets the contrast rules", bundle: .module, comment: "ThemeEditor control text.")), systemImage: "checkmark.circle.fill")
                    .foregroundStyle(palette[.statusSuccess])
                    .font(metrics.typography.callout)
            } else {
                ForEach(current) { issue in
                    HStack(alignment: .top, spacing: metrics.spacing.s3) {
                        Button {
                            // Show the color the issue names, so it can be fixed right away.
                            if let token = issue.token {
                                selectedTab = "Colors"
                                editingHighContrast = issue.appearance.isHighContrast
                                filter = token.rawValue
                                changedOnly = false
                                pickedDark = issue.appearance.isDark
                            } else { selectedTab = "Metrics" }
                        } label: {
                            Label(issue.appearance == appearance ? issue.message : "\(issue.appearance): \(issue.message)", systemImage: issue.severity == .error ? "xmark.octagon.fill" : "exclamationmark.triangle.fill")
                                .foregroundStyle(palette[issue.severity == .error ? .statusDanger : .statusWarning])
                                .font(metrics.typography.caption)
                                .multilineTextAlignment(.leading)
                                .lumenWrapsWithoutTruncating()
                        }
                        .buttonStyle(.lumenPlain).lumenFocusRing()
                        .disabled(issue.token == nil && issue.fix == nil)
                        .help(issue.token.map { lumenLocalized(String(localized: "Show %@", defaultValue: "Show \($0.rawValue)", bundle: .module, comment: "ThemeEditor message; placeholders contain the related value.")) } ?? "")
                        if issue.fix != nil {
                            Button(lumenLocalized(String(localized: "Fix", bundle: .module, comment: "ThemeEditor control text."))) {
                                do {
                                    try session.fix(issue)
                                    saveError = nil
                                    validated = LumenValidator.issues(for: self.draft, in: registry)
                                } catch { saveError = error.localizedDescription }
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                }
            }
        }
    }

    private func footer(_ issues: [LumenIssue]) -> some View {
        let hasErrors = issues.contains { $0.severity == .error }
        return VStack(alignment: .leading, spacing: metrics.spacing.s3) {
            if let saveError {
                Label(saveError, systemImage: "xmark.octagon.fill")
                    .foregroundStyle(palette[.statusDanger])
                    .font(metrics.typography.caption)
                    .lumenWrapsWithoutTruncating()
            }
            HStack {
                Spacer()
                Button(lumenLocalized(String(localized: "Undo", bundle: .module, comment: "ThemeEditor control text."))) { session.undo() }
                    .disabled(!session.canUndo)
                    .keyboardShortcut("z", modifiers: .command)
                Button(lumenLocalized(String(localized: "Redo", bundle: .module, comment: "ThemeEditor control text."))) { session.redo() }
                    .disabled(!session.canRedo)
                    .keyboardShortcut("z", modifiers: [.command, .shift])
                Button(lumenLocalized(String(localized: "Cancel", bundle: .module, comment: "ThemeEditor control text.")), role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(editsInPlace ? lumenLocalized(String(localized: "Save Changes", bundle: .module, comment: "ThemeEditor display text.")) : lumenLocalized(String(localized: "Save Theme", bundle: .module, comment: "ThemeEditor display text."))) { save() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(session.name.trimmingCharacters(in: .whitespaces).isEmpty || hasErrors)
                    .help(hasErrors ? lumenLocalized(String(localized: "Fix the validation errors to save", bundle: .module, comment: "ThemeEditor display text.")) : editsInPlace ? lumenLocalized(String(localized: "Save the changes to this theme", bundle: .module, comment: "ThemeEditor display text.")) : lumenLocalized(String(localized: "Save as a user theme", bundle: .module, comment: "ThemeEditor display text.")))
            }
        }
        .padding(metrics.spacing.s5)
    }

    /// Writes only what was changed.
    private func save() {
        // The shown checks can trail the last edit by `validationDelay`; Save checks the overrides as
        // they are now.
        let current = LumenValidator.issues(for: draft, in: registry)
        validated = current
        guard !current.contains(where: { $0.severity == .error }) else { return }
        do {
            try session.save()
            dismiss()
        } catch {
            saveError = error.localizedDescription
        }
    }
}

/// Native theme editor: start from any theme, change colors with system color wells, watch the
/// miniature and the validation update live, and save a partial theme that inherits the rest.
///
/// Tokens are listed in the registry's groups (the app's packs decide them), with a filter field
/// and a "Changed only" toggle. Each check the validator reports links to the color it names.
public struct LumenThemeEditor: View {
    private let base: LumenTheme
    private let explicitStore: LumenThemeStore?
    private let editsInPlace: Bool
    @Environment(\.lumenStore) private var environmentStore

    /// - Parameters:
    ///   - store: by default the active store (`LumenThemeStore.active`), not the one an enclosing
    ///     `.lumenPaletteRoot(store:)` injected. Under a second store, pass it (for example from
    ///     `@Environment(\.lumenStore)` in the presenting view), as `LumenThemeGallery` does, or use
    ///     `init(basedOn:editsInPlace:)`.
    ///   - editsInPlace: for a user theme, Save writes the changes into its own file; otherwise
    ///     Save makes a new theme based on `base`.
    public init(base: LumenTheme, store: LumenThemeStore = .active, editsInPlace: Bool) {
        self.base = base
        self.explicitStore = store
        self.editsInPlace = editsInPlace
    }

    /// An editor that saves a new theme based on `base`. `store` defaults to the active store, as
    /// in `init(base:store:editsInPlace:)`; under a second store, pass it.
    public init(base: LumenTheme, store: LumenThemeStore = .active) {
        self.init(base: base, store: store, editsInPlace: false)
    }

    /// An editor that works in the store found in `\.lumenStore` at render time (the one an enclosing
    /// `lumenPaletteRoot(store:)` or `.environment(\.lumenStore, _)` supplies; the active store outside
    /// any). Place it inside that root: the environment flows from outer to inner. A different store in
    /// the environment starts a fresh editing session.
    ///
    /// - Parameter editsInPlace: as in `init(base:store:editsInPlace:)`.
    public init(basedOn base: LumenTheme, editsInPlace: Bool = false) {
        self.base = base
        self.explicitStore = nil
        self.editsInPlace = editsInPlace
    }

    /// The registry's groups after the filter field and "Changed only": a case-insensitive match
    /// on the token name or its group title. Empty groups are dropped; order is kept.
    public nonisolated static func groups(in registry: LumenRegistry, matching query: String,
                                          within changed: Set<LumenToken>? = nil) -> [(title: String, tokens: [LumenToken])] {
        LumenThemeEditorContent.groups(in: registry, matching: query, within: changed)
    }

    /// Whether the editor offers an opacity slider for `token`: the tint roles and component roles;
    /// foregrounds and the grounds themselves stay opaque.
    public nonisolated static func supportsOpacity(_ token: LumenToken, in registry: LumenRegistry) -> Bool {
        LumenThemeEditorContent.supportsOpacity(token, in: registry)
    }

    public var body: some View {
        let store = explicitStore ?? environmentStore
        LumenThemeEditorContent(base: base, store: store, editsInPlace: editsInPlace)
            .id(ObjectIdentifier(store))
    }
}

#Preview("Theme editor") {
    LumenThemeEditor(base: LumenThemes.midnight,
                     store: LumenThemeStore(registry: .core, configuration: .init(appName: "LumenPreview"),
                                            themes: LumenRegistry.core.galleryThemes, persistsSelection: false))
        .frame(width: 760, height: 600)
}

extension EnvironmentValues {
    @Entry var lumenThemeEditorInspectorWidth: (min: CGFloat, ideal: CGFloat, max: CGFloat)? = nil
}

public extension View {
    /// Overrides the findings column's widths in points. The split divider remains resizable.
    /// Automatic widths otherwise follow typography and have no upper cap.
    func lumenThemeEditorInspectorWidth(min: CGFloat, ideal: CGFloat, max: CGFloat) -> some View {
        environment(\.lumenThemeEditorInspectorWidth, (min, ideal, max))
    }
}

/// A color well and its identity always share one row. Value metadata follows the name instead
/// of competing with it, so narrow editor columns cannot detach a token from its swatch.
struct LumenThemeColorControl: View {
    let name: String
    @Binding var selection: Color
    let supportsOpacity: Bool
    let value: String
    let isOverridden: Bool
    @Environment(\.lumenMetrics) private var metrics
    @Environment(\.lumenPalette) private var palette

    var body: some View {
        HStack(alignment: .top, spacing: metrics.spacing.s4) {
            ColorPicker(name, selection: $selection, supportsOpacity: supportsOpacity)
                .labelsHidden()
                .fixedSize()
            VStack(alignment: .leading, spacing: metrics.spacing.s1) {
                Text(name).lineLimit(nil).lumenWrapsWithoutTruncating()
                Text(value)
                    .foregroundStyle(palette[isOverridden ? .fgPrimary : .fgTertiary])
                    .lineLimit(nil).lumenWrapsWithoutTruncating()
            }
            .font(metrics.typography.monoCaption)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
