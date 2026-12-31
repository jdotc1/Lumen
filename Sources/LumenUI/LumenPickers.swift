import AppKit
import SwiftUI
import LumenTokens

// Square color wells, a list wizard step, card field lists, swatch menus, an icon picker, a permissions grid
// and a managed tool row.

// MARK: Color wells

/// A color in a rounded square with a hairline ring, opening the system color panel.
public struct LumenColorWell: View {
    @Binding private var color: Color
    private let title: String
    private let supportsOpacity: Bool

    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics
    @Environment(\.lumenRendersOffscreen) private var rendersOffscreen

    /// - Parameter title: the spoken name and help ("Background", "Bright Red").
    public init(_ title: String, color: Binding<Color>, supportsOpacity: Bool = false) {
        self.title = title
        _color = color
        self.supportsOpacity = supportsOpacity
    }

    public var body: some View {
        // The swatch sits inside a ring, inset by s1 so the ring's radius is the swatch's plus s1.
        RoundedRectangle(cornerRadius: metrics.radius.xs, style: .continuous)
            .fill(color)
            .overlay {
                RoundedRectangle(cornerRadius: metrics.radius.xs, style: .continuous)
                    .strokeBorder(palette[.borderSubtle], lineWidth: metrics.stroke.hairline)
            }
            .frame(width: metrics.layout.controlHeight, height: metrics.layout.controlHeight)
            .padding(metrics.spacing.s1)
            .overlay {
                RoundedRectangle(cornerRadius: metrics.radius.xs + metrics.spacing.s1, style: .continuous)
                    .strokeBorder(palette[.borderDefault], lineWidth: metrics.stroke.hairline)
            }
            .allowsHitTesting(false)   // under a well this faint it would take the clicks
            .overlay {
                if !rendersOffscreen {
                    // The system's well takes the clicks, over the whole swatch; the drawn one is what shows.
                    LumenSystemColorWell(color: $color, supportsOpacity: supportsOpacity)
                        .opacity(0.02)
                }
            }
            .help(title)
            .accessibilityElement(children: .combine)
            .accessibilityLabel(title)
    }
}

/// The system's color well at the size it is given. SwiftUI's `ColorPicker` keeps its own.
private struct LumenSystemColorWell: NSViewRepresentable {
    @Binding var color: Color
    let supportsOpacity: Bool

    func makeCoordinator() -> Coordinator { Coordinator(color: $color) }

    func makeNSView(context: Context) -> NSColorWell {
        let well = NSColorWell(style: .default)
        well.target = context.coordinator
        well.action = #selector(Coordinator.choose)
        return well
    }

    func updateNSView(_ well: NSColorWell, context: Context) {
        context.coordinator.color = $color
        if well.supportsAlpha != supportsOpacity { well.supportsAlpha = supportsOpacity }
        if well.isEnabled != context.environment.isEnabled { well.isEnabled = context.environment.isEnabled }
        // Not while the color panel's own choice comes back: it would lose its place there.
        if color != context.coordinator.chosen {
            context.coordinator.chosen = nil
            let color = NSColor(color)
            if well.color != color { well.color = color }
        }
    }

    static func dismantleNSView(_ well: NSColorWell, coordinator: Coordinator) {
        well.deactivate()
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: NSColorWell, context: Context) -> CGSize? {
        proposal.replacingUnspecifiedDimensions(by: nsView.intrinsicContentSize)
    }

    @MainActor final class Coordinator: NSObject {
        var color: Binding<Color>
        var chosen: Color?

        init(color: Binding<Color>) { self.color = color }

        @objc func choose(_ well: NSColorWell) {
            let color = Color(nsColor: well.color)
            chosen = color
            self.color.wrappedValue = color
        }
    }
}

/// Color wells in a labelled grid: a name per row and a column per variant (ANSI Colors × Normal /
/// Bright).
public struct LumenColorGrid: View {
    private let rows: [String]
    private let columns: [String]
    private let color: (_ row: Int, _ column: Int) -> Binding<Color>

    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics

    public init(rows: [String], columns: [String], color: @escaping (_ row: Int, _ column: Int) -> Binding<Color>) {
        self.rows = rows
        self.columns = columns
        self.color = color
    }

    public var body: some View {
        Grid(alignment: .trailing, horizontalSpacing: metrics.spacing.s4, verticalSpacing: metrics.spacing.s3) {
            GridRow {
                Text("")
                ForEach(columns.indices, id: \.self) { column in
                    Text(columns[column]).font(metrics.typography.caption).foregroundStyle(palette[.fgSecondary])
                        .gridColumnAlignment(.center)
                }
            }
            ForEach(rows.indices, id: \.self) { row in
                GridRow {
                    Text(rows[row]).font(metrics.typography.callout).foregroundStyle(palette[.fgSecondary])
                    ForEach(columns.indices, id: \.self) { column in
                        LumenColorWell("\(columns[column]) \(rows[row])", color: color(row, column))
                    }
                }
            }
        }
    }
}

// MARK: Swatch strips and icon picker

/// A palette as a strip of color bars, for menu items and pickers.
public struct LumenSwatchStrip: View {
    private let colors: [Color]
    private let width: CGFloat
    private let height: CGFloat
    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics

    public init(_ colors: [Color], width: CGFloat = 22, height: CGFloat = 14) {
        self.colors = colors
        self.width = width
        self.height = height
    }

    public var body: some View {
        HStack(spacing: 0) {
            ForEach(colors.indices, id: \.self) { index in colors[index] }
        }
        .frame(width: width, height: height)
        .clipShape(.rect(cornerRadius: metrics.radius.xs, style: .continuous))
        // A sub-hairline: a 1 pt edge would swallow a swatch this small.
        .overlay { RoundedRectangle(cornerRadius: metrics.radius.xs, style: .continuous).strokeBorder(palette[.borderSubtle], lineWidth: 0.5) }
        .accessibilityHidden(true)
    }

    /// The strip as an `NSImage` (not a template), for native menu items.
    @MainActor
    public static func image(_ colors: [Color], width: CGFloat = 22, height: CGFloat = 14, scale: CGFloat = 2) -> NSImage? {
        let renderer = ImageRenderer(content: LumenSwatchStrip(colors, width: width, height: height).padding(0.5))
        renderer.scale = scale
        guard let cgImage = renderer.cgImage else { return nil }
        let image = NSImage(cgImage: cgImage, size: NSSize(width: width + 1, height: height + 1))
        image.isTemplate = false
        return image
    }
}

/// A native menu item led by a palette strip: `Menu { Button { … } label: { LumenSwatchMenuLabel("Rainbow", colors: …) } }`.
public struct LumenSwatchMenuLabel: View {
    private let title: String
    private let colors: [Color]
    @Environment(\.displayScale) private var displayScale

    public init(_ title: String, colors: [Color]) {
        self.title = title
        self.colors = colors
    }

    public var body: some View {
        Label {
            Text(title)
        } icon: {
            if let image = LumenSwatchStrip.image(colors, scale: max(displayScale, 2)) { Image(nsImage: image) }
        }
    }
}

/// One choice in a `LumenIconPicker`.
public struct LumenIconChoice: Identifiable, Hashable, Sendable {
    public let id: String
    public let systemImage: String
    public let hue: LumenToken

    public init(id: String, systemImage: String, hue: LumenToken) {
        self.id = id
        self.systemImage = systemImage
        self.hue = hue
    }
}

/// A large icon with a chevron that opens a grid of icons to pick from, with actions under it
/// (such as Choose Image… and Use Default Image).
public struct LumenIconPicker: View {
    @Binding private var selection: String
    private let choices: [LumenIconChoice]
    private let size: CGFloat
    private let actions: [LumenBarAction]
    @State private var isOpen = false

    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics

    /// - Parameter actions: shown under the grid ("Choose Image…", "Use Default Image").
    public init(selection: Binding<String>, choices: [LumenIconChoice], size: CGFloat = 44, actions: [LumenBarAction] = []) {
        _selection = selection
        self.choices = choices
        self.size = size
        self.actions = actions
    }

    private var current: LumenIconChoice? { choices.first { $0.id == selection } ?? choices.first }

    public var body: some View {
        Button { isOpen.toggle() } label: {
            HStack(alignment: .center, spacing: metrics.spacing.s2) {
                if let current { LumenIconTile(current.systemImage, hue: current.hue, size: size) }
                LumenSymbol("chevron.down").font(.system(size: metrics.layout.disclosureGlyph, weight: .bold)).foregroundStyle(palette[.fgSecondary])
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help(lumenLocalized(String(localized: "Choose Icon", bundle: .module, comment: "Pickers tooltip.")))
        .accessibilityLabel(lumenLocalized(String(localized: "Choose Icon", bundle: .module, comment: "Pickers control text.")))
        .popover(isPresented: $isOpen, arrowEdge: .bottom) { grid }
    }

    private var grid: some View {
        VStack(alignment: .leading, spacing: metrics.spacing.s4) {
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(40), spacing: metrics.spacing.s3), count: 4), spacing: metrics.spacing.s3) {
                ForEach(choices) { choice in
                    Button { selection = choice.id; isOpen = false } label: {
                        LumenIconTile(choice.systemImage, hue: choice.hue, size: metrics.layout.tileProminent)
                            .padding(3)
                            .overlay {
                                if choice.id == selection {
                                    RoundedRectangle(cornerRadius: metrics.radius.md, style: .continuous)
                                        .strokeBorder(palette[.accent], lineWidth: metrics.stroke.focus)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(choice.id == selection ? [.isSelected, .isButton] : .isButton)
                }
            }
            if !actions.isEmpty {
                Rectangle().fill(palette[.borderSubtle]).frame(height: metrics.stroke.hairline)
                ForEach(distinct: actions) { action in
                    Button(action.title) { isOpen = false; action.perform() }
                        .buttonStyle(.lumenBare)
                        .font(metrics.typography.callout)
                        .foregroundStyle(palette[.fgPrimary])
                        .disabled(!action.isEnabled)
                        .lumenDisabledFade(action.isEnabled)
                }
            }
        }
        .padding(metrics.spacing.s5)
        .lumenRaisedGround()
    }
}

// MARK: Wizard step

/// One option in a `LumenWizardStep`.
public struct LumenWizardChoice: Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let detail: String?
    public let systemImage: String
    public let hue: LumenToken

    public init(id: String, title: String, detail: String? = nil, systemImage: String, hue: LumenToken) {
        self.id = id
        self.title = title
        self.detail = detail
        self.systemImage = systemImage
        self.hue = hue
    }
}

/// A step of a sheet wizard that picks one thing (such as the kind of account to add): a title,
/// a list of large-icon rows, "Step 1 of 2", and Cancel / Back / Next. Double-click a row to go on.
public struct LumenWizardStep: View {
    private let title: String
    private let choices: [LumenWizardChoice]
    @Binding private var selection: String?
    private let step: Int
    private let stepCount: Int
    private let nextTitle: String
    private let onCancel: () -> Void
    private let onBack: (() -> Void)?
    private let onNext: () -> Void

    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics
    @Environment(\.lumenRendersOffscreen) private var rendersOffscreen

    /// - Parameters:
    ///   - step: this step, from 1.
    ///   - onBack: shows Back; `nil` on the first step.
    public init(_ title: String, choices: [LumenWizardChoice], selection: Binding<String?>, step: Int = 1, of stepCount: Int = 1,
                nextTitle: String = LumenOtherDefaultStrings.next, onCancel: @escaping () -> Void, onBack: (() -> Void)? = nil, onNext: @escaping () -> Void) {
        self.title = title
        self.choices = choices
        _selection = selection
        self.step = step
        self.stepCount = stepCount
        self.nextTitle = nextTitle
        self.onCancel = onCancel
        self.onBack = onBack
        self.onNext = onNext
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: metrics.spacing.s5) {
            Text(title).font(metrics.typography.headline).foregroundStyle(palette[.fgPrimary]).accessibilityAddTraits(.isHeader)
            // The card hugs its choices and scrolls only when they don't fit (a greedy scroll view
            // would stretch it into an empty well); the choices start at its top.
            Group {
                if rendersOffscreen { list } else { ViewThatFits(in: .vertical) { list; ScrollView { list } } }
            }
            .frame(maxWidth: .infinity, alignment: .top)
            .padding(metrics.spacing.s2)
            .lumenChrome(.card)
            HStack(spacing: metrics.spacing.s3) {
                if stepCount > 1 {
                    Text(lumenLocalized(String(localized: "Step %lld of %lld", defaultValue: "Step \(step) of \(stepCount)", bundle: .module, comment: "Pickers control text."))).font(metrics.typography.caption).foregroundStyle(palette[.fgTertiary])
                }
                Spacer(minLength: metrics.spacing.s4)
                Button(lumenLocalized(String(localized: "Cancel", bundle: .module, comment: "Pickers control text.")), action: onCancel).buttonStyle(.lumenQuiet).keyboardShortcut(.cancelAction).fixedSize()
                if let onBack { Button(lumenLocalized(String(localized: "Back", bundle: .module, comment: "Pickers control text.")), action: onBack).buttonStyle(.lumenQuiet).fixedSize() }
                Button(nextTitle, action: onNext)
                    .buttonStyle(.lumenPrimary)
                    .keyboardShortcut(.defaultAction)
                    .disabled(selection == nil)
                    .fixedSize()
            }
        }
        .padding(metrics.spacing.s6)
    }

    private var list: some View {
        VStack(spacing: metrics.spacing.s1) {
            ForEach(choices) { choice in
                let selected = choice.id == selection
                HStack(spacing: metrics.spacing.s5) {
                    LumenIconTile(choice.systemImage, hue: choice.hue, size: metrics.layout.tileHeader)
                    VStack(alignment: .leading, spacing: metrics.spacing.s1) {
                        Text(choice.title).font(metrics.typography.body).foregroundStyle(palette[selected ? .accentFilledForeground : .fgPrimary])
                        if let detail = choice.detail {
                            Text(detail).font(metrics.typography.caption)
                                .foregroundStyle(selected ? palette[.accentFilledForeground].opacity(LumenRowColors.selectedSecondaryOpacity) : palette[.fgTertiary])
                        }
                    }
                    Spacer(minLength: 0)
                }
                .padding(metrics.spacing.s3)
                // A picker's choice: the filled accent with white text, as menus and pickers select.
                .background(selected ? palette[.accentFilled] : .clear, in: .rect(cornerRadius: metrics.radius.md, style: .continuous))
                .contentShape(.rect)
                // A click selects at once; a double-click also goes on.
                .lumenSelectAndOpen(select: { selection = choice.id }, open: onNext)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(selected ? [.isSelected, .isButton] : .isButton)
            }
        }
    }
}

// MARK: Field list

/// A labelled value in a `LumenFieldList`: the label at the leading edge, a borderless field (or any
/// control) at the trailing edge.
public struct LumenFieldRow<Control: View>: View {
    private let label: String
    private let control: Control

    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics

    public init(_ label: String, @ViewBuilder control: () -> Control) {
        self.label = label
        self.control = control()
    }

    public var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: metrics.spacing.s5) {
                labelView.fixedSize()
                Spacer(minLength: metrics.spacing.s4)
                control
            }
            VStack(alignment: .leading, spacing: metrics.spacing.s2) {
                labelView.fixedSize(horizontal: false, vertical: true)
                control.frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .frame(minHeight: metrics.layout.controlHeight + 2 * metrics.spacing.s1)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }

    private var labelView: some View {
        Text(label).font(metrics.typography.body).foregroundStyle(palette[.fgPrimary])
    }
}

public extension LumenFieldRow {
    /// A borderless text (or secure) field, right-aligned, with a quiet prompt ("(optional)").
    init(_ label: String, text: Binding<String>, prompt: String = "", secure: Bool = false) where Control == LumenInlineField {
        self.init(label) { LumenInlineField(text: text, prompt: prompt, secure: secure) }
    }
}

/// The borderless, right-aligned field of a `LumenFieldRow`.
public struct LumenInlineField: View {
    @Binding private var text: String
    private let prompt: String
    private let secure: Bool

    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics
    @Environment(\.lumenRendersOffscreen) private var rendersOffscreen
    @FocusState private var focused: Bool

    public init(text: Binding<String>, prompt: String = "", secure: Bool = false) {
        _text = text
        self.prompt = prompt
        self.secure = secure
    }

    public var body: some View {
        Group {
            if rendersOffscreen {
                Text(text.isEmpty ? prompt : (secure ? String(repeating: "•", count: text.count) : text))
                    .foregroundStyle(palette[text.isEmpty ? .fgTertiary : .fgSecondary])
            } else if secure {
                SecureField("", text: $text, prompt: Text(prompt).foregroundStyle(palette[.fgTertiary]))
                    .textFieldStyle(.plain).foregroundStyle(palette[focused ? .fgPrimary : .fgSecondary])
                    .focused($focused)
            } else {
                TextField("", text: $text, prompt: Text(prompt).foregroundStyle(palette[.fgTertiary]))
                    .lumenFieldStyle(.plain).foregroundStyle(palette[focused ? .fgPrimary : .fgSecondary])
                    .focused($focused)
            }
        }
        .font(metrics.typography.body)
        .multilineTextAlignment(.trailing)
        .lineLimit(1)
        .frame(minWidth: 0, idealWidth: 260 * max(1, metrics.layout.controlHeight / LumenMetrics.standard.layout.controlHeight),
               maxWidth: .infinity, alignment: .trailing)
        // Borderless at rest; while editing it shows the fields' focus edge, as every Lumen field does.
        .padding(.horizontal, metrics.layout.fieldInset)
        .frame(minHeight: metrics.layout.controlHeight)
        .overlay {
            RoundedRectangle(cornerRadius: metrics.radius.sm, style: .continuous)
                .strokeBorder(palette[.borderFocus], lineWidth: metrics.stroke.regular)
                .opacity(focused ? 1 : 0)
        }
    }
}

/// A titled form on a settings card: the item's tile, title and subtitle, then `LumenFieldRow`s with
/// hairlines between them.
public struct LumenFieldList<Content: View>: View {
    private let title: String
    private let subtitle: String?
    private let systemImage: String
    private let hue: LumenToken
    private let content: Content

    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics

    /// - Parameters:
    ///   - subtitle: a quiet line under the title (the protocol, the kind).
    ///   - content: `LumenFieldRow`s; the card puts hairlines between them.
    public init(_ title: String, subtitle: String? = nil, systemImage: String, hue: LumenToken, @ViewBuilder content: () -> Content) {
        self.title = title
        self.subtitle = subtitle
        self.systemImage = systemImage
        self.hue = hue
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: metrics.spacing.s5) {
            HStack(spacing: metrics.spacing.s5) {
                LumenIconTile(systemImage, hue: hue, size: metrics.layout.tilePaneHeader)
                VStack(alignment: .leading, spacing: metrics.spacing.s1) {
                    Text(title).font(metrics.typography.headline).foregroundStyle(palette[.fgPrimary]).accessibilityAddTraits(.isHeader)
                    if let subtitle {
                        Text(subtitle).font(metrics.typography.caption).foregroundStyle(palette[.fgTertiary])
                    }
                }
            }
            LumenSettingsCard { content }
        }
    }
}

// MARK: Permissions grid

/// Unix permissions as Read / Write / Execute checkboxes for User, Group and World, with the octal
/// value (editable) and its rw-r--r-- form, such as for an uploaded file's permissions.
public struct LumenPermissionsGrid: View {
    @Binding private var mode: Int
    @State private var draft: LumenFieldDraft

    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics
    @Environment(\.lumenCodeFont) private var codeFont
    @Environment(\.lumenRendersOffscreen) private var rendersOffscreen

    /// - Parameter mode: the permission bits, such as `0o644`. Set-user-ID, set-group-ID and sticky
    ///   (`0o4755`) show in the octal value; any bits above them, such as a file's type, are kept.
    public init(mode: Binding<Int>) {
        _mode = mode
        _draft = State(initialValue: LumenFieldDraft(Self.octal(mode.wrappedValue)))   // offscreen renders run no onAppear
    }

    private static let classes = [lumenLocalized(String(localized: "User", bundle: .module, comment: "File permissions owner class.")), lumenLocalized(String(localized: "Group", bundle: .module, comment: "Pickers display text.")), lumenLocalized(String(localized: "World", bundle: .module, comment: "File permissions other users class."))]
    private static let rights = [(lumenLocalized(String(localized: "Read", bundle: .module, comment: "Pickers display text.")), 4), (lumenLocalized(String(localized: "Write", bundle: .module, comment: "Pickers display text.")), 2), (lumenLocalized(String(localized: "Execute", bundle: .module, comment: "Pickers display text.")), 1)]

    /// "0644" for `0o644`, "4755" for `0o4755`.
    public static func octal(_ mode: Int) -> String { String(mode & 0o7777, radix: 8).leftPadded(to: 4) }

    /// The mode in `text` ("644", "0755", "4755"), or `nil` when it isn't octal permissions.
    public static func mode(from text: String) -> Int? {
        let digits = text.trimmingCharacters(in: .whitespaces)
        guard (3...4).contains(digits.count), digits.allSatisfy({ ("0"..."7").contains($0) }) else { return nil }
        return Int(digits, radix: 8)
    }

    /// `mode` with the permissions in `text` when it was edited to some, keeping the bits the octal
    /// value doesn't show.
    static func applying(_ text: String?, to mode: Int) -> Int {
        text.flatMap(Self.mode(from:)).map { mode & ~0o7777 | $0 } ?? mode
    }

    /// "rw-r--r--" for `0o644`.
    public static func symbolic(_ mode: Int) -> String {
        (0..<3).map { group in
            let bits = (mode >> (6 - group * 3)) & 7
            return (bits & 4 != 0 ? "r" : "-") + (bits & 2 != 0 ? "w" : "-") + (bits & 1 != 0 ? "x" : "-")
        }.joined()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: metrics.spacing.s5) {
            ViewThatFits(in: .horizontal) {
                Grid(alignment: .leading, horizontalSpacing: metrics.spacing.s6, verticalSpacing: metrics.spacing.s4) {
                    ForEach(Self.classes.indices, id: \.self) { group in
                        GridRow {
                            classLabel(group).gridColumnAlignment(.trailing)
                            rights(group)
                        }
                    }
                }
                .fixedSize(horizontal: true, vertical: false)
                VStack(alignment: .leading, spacing: metrics.spacing.s4) {
                    ForEach(Self.classes.indices, id: \.self) { group in
                        VStack(alignment: .leading, spacing: metrics.spacing.s2) {
                            classLabel(group)
                            LumenFlowLayout(spacing: metrics.spacing.s4, lineSpacing: metrics.spacing.s2) {
                                rights(group)
                            }
                        }
                    }
                }
            }
            HStack(spacing: metrics.spacing.s4) {
                Text(lumenLocalized(String(localized: "Octal:", bundle: .module, comment: "Pickers control text."))).font(metrics.typography.body).foregroundStyle(palette[.fgSecondary])
                OctalField(draft: $draft, commit: commit)
                Text(Self.symbolic(mode)).font((codeFont ?? .standard).font(sizeDelta: -1)).foregroundStyle(palette[.fgTertiary])
            }
        }
        .onChange(of: Self.octal(mode)) { _, new in draft.follow(new) }
    }

    /// Applies the octal text if it was edited, then a checkbox's `change`, as one write.
    private func commit(_ change: (Int) -> Int = { $0 }) {
        let updated = change(Self.applying(draft.edited, to: mode))
        if updated != mode { mode = updated }
        draft.reset(to: Self.octal(mode))
    }

    private func classLabel(_ group: Int) -> some View {
        Text(Self.classes[group] + ":").font(metrics.typography.body).foregroundStyle(palette[.fgSecondary])
    }

    private func rights(_ group: Int) -> some View {
        ForEach(Self.rights, id: \.0) { right in
            let bit = right.1 << (6 - group * 3)
            Toggle(right.0, isOn: Binding(get: { mode & bit != 0 }, set: { isOn in commit { isOn ? $0 | bit : $0 & ~bit } }))
                .toggleStyle(.lumenCheckbox)
                .fixedSize()
        }
    }

    /// The octal value, typed freely and applied on Return or when the field loses focus (typing "7"
    /// on the way to "755" is not a mode, so a binding that dropped it made the field uneditable);
    /// text that isn't a mode reverts.
    private struct OctalField: View {
        @Binding var draft: LumenFieldDraft
        let commit: ((Int) -> Int) -> Void
        @FocusState private var focused: Bool
        @Environment(\.lumenMetrics) private var metrics
        @Environment(\.lumenCodeFont) private var codeFont

        var body: some View {
            LumenFieldInput(text: $draft.text, font: (codeFont ?? .standard).font(sizeDelta: -1), focus: $focused, onSubmit: { commit { $0 } })
                .padding(.horizontal, metrics.layout.fieldInset)
                .frame(width: 60, height: metrics.layout.controlHeight, alignment: .leading)
                .lumenChrome(.field, focused: focused)
                .onChange(of: focused) { _, isFocused in if !isFocused { commit { $0 } } }
                .accessibilityLabel(lumenLocalized(String(localized: "Octal permissions", bundle: .module, comment: "Pickers control text.")))
        }
    }
}

private extension String {
    func leftPadded(to length: Int) -> String {
        count >= length ? self : String(repeating: "0", count: length - count) + self
    }
}

// MARK: Managed tool row

/// What a managed tool is doing.
public enum LumenToolInstallState: Sendable, Hashable {
    case available
    case installing
    case installed
}

/// A tool the app can install and manage (such as a language server): its package icon, name and dim
/// version, an Install button like `LumenItemCard`'s (Installed when done), a ⋯ menu, and a description
/// with a link.
public struct LumenManagedToolRow<MenuContent: View>: View {
    private let name: String
    private let version: String?
    private let detail: String?
    private let systemImage: String
    private let hue: LumenToken
    private let state: LumenToolInstallState
    private let onInstall: () -> Void
    private let learnMore: LumenBarAction?
    private let menu: MenuContent

    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics
    @Environment(\.lumenRendersOffscreen) private var rendersOffscreen

    /// - Parameters:
    ///   - version: shown dim after the name.
    ///   - detail: a line under a hairline, with `learnMore` after it.
    ///   - state: Install, a spinner while installing, or Installed.
    ///   - menu: the ⋯ menu's items (Copy URL, Install Version…).
    public init(_ name: String, version: String? = nil, detail: String? = nil, systemImage: String = "shippingbox.fill",
                hue: LumenToken = .hueOrange, state: LumenToolInstallState, onInstall: @escaping () -> Void,
                learnMore: LumenBarAction? = nil, @ViewBuilder menu: () -> MenuContent) {
        self.name = name
        self.version = version
        self.detail = detail
        self.systemImage = systemImage
        self.hue = hue
        self.state = state
        self.onInstall = onInstall
        self.learnMore = learnMore
        self.menu = menu()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: metrics.spacing.s3) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: metrics.spacing.s4) {
                    identity.fixedSize(horizontal: true, vertical: false)
                    Spacer(minLength: metrics.spacing.s4)
                    actions
                }
                VStack(alignment: .leading, spacing: metrics.spacing.s3) {
                    identity.fixedSize(horizontal: false, vertical: true)
                    actions.frame(maxWidth: .infinity, alignment: .trailing)
                }
            }
            if detail != nil || learnMore != nil {
                Rectangle().fill(palette[.borderSubtle]).frame(height: metrics.stroke.hairline)
                LumenFlowLayout(spacing: metrics.spacing.s2, lineSpacing: metrics.spacing.s2) {
                    if let detail { Text(detail).foregroundStyle(palette[.fgSecondary]).fixedSize(horizontal: false, vertical: true) }
                    if let learnMore {
                        Button(learnMore.title, action: learnMore.perform).buttonStyle(.lumenBare).foregroundStyle(palette[.fgLink]).lumenLinkPointer()
                    }
                }
                .font(metrics.typography.caption)
                // Under the name: the icon's column plus the gap after it.
                .padding(.leading, metrics.iconSize.large + metrics.spacing.s4)
            }
        }
        .padding(metrics.spacing.s5)
        .lumenChrome(.card)
        .accessibilityElement(children: .contain)
    }

    private var identity: some View {
        HStack(alignment: .firstTextBaseline, spacing: metrics.spacing.s4) {
            LumenSymbol(systemImage).font(.system(size: metrics.iconSize.large)).foregroundStyle(palette.symbolInk(hue, on: .bgElevated))
                .frame(width: metrics.iconSize.large)
            Text("\(Text(name).foregroundColor(palette[.fgPrimary]).fontWeight(.semibold))\(Text(version.map { "  " + $0 } ?? "").foregroundColor(palette[.fgTertiary]))")
                .font(metrics.typography.callout)
                .lumenNeverTruncates(name + (version.map { "  " + $0 } ?? ""))
                .layoutPriority(1)
        }
    }

    private var actions: some View {
        HStack(spacing: metrics.spacing.s4) {
            stateControl
            more
        }
    }

    @ViewBuilder private var stateControl: some View {
        switch state {
        case .available:
            // One Install button (the extension card's too): the tinted panel-action style, 24 pt, 13 pt.
            Button(lumenLocalized(String(localized: "Install", bundle: .module, comment: "Pickers control text.")), action: onInstall)
                .buttonStyle(LumenTintedButtonStyle())
                .fixedSize()
        case .installing:
            LumenProgressRing(progress: nil).frame(width: metrics.iconSize.large, height: metrics.iconSize.large)
        case .installed:
            Text(lumenLocalized(String(localized: "Installed", bundle: .module, comment: "Pickers control text."))).font(metrics.typography.caption.weight(.semibold)).foregroundStyle(palette[.fgTertiary])
        }
    }

    private var more: some View {
        LumenMenuButton(help: lumenLocalized(String(localized: "More", bundle: .module, comment: "Pickers display text."))) { menu } label: {
            LumenSymbol("ellipsis.circle").font(.system(size: metrics.layout.toolbarGlyphSize)).foregroundStyle(palette[.fgSecondary])
        }
        .accessibilityLabel(lumenLocalized(String(localized: "More", bundle: .module, comment: "Pickers control text.")))
    }
}
