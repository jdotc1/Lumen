import AppKit
import SwiftUI
import LumenTokens

// Settings and form controls: a themed checkbox, number fields, controls
// inside sentences, checkbox grids, inherited values, cards of integration rows, editable lists and
// master-detail panes.

// MARK: Checkbox

/// A checkbox drawn in the theme: a filled-accent square (`accent.filled`) with a white check when
/// on, a `border.control` square when off.
/// Click the box or its label. Use it where native checkboxes would clash with a themed pane.
public struct LumenCheckboxStyle: ToggleStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        Chrome(configuration: configuration)
    }

    private struct Chrome: View {
        let configuration: Configuration
        @Environment(\.lumenPalette) private var palette
        @Environment(\.lumenMetrics) private var metrics
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            Button { configuration.isOn.toggle() } label: {
                HStack(alignment: .firstTextBaseline, spacing: metrics.spacing.s3) {
                    LumenCheckboxBox(state: configuration.isOn)
                        .lumenSeatsOnText()
                    configuration.label.foregroundStyle(palette[.fgPrimary])
                }
                .contentShape(.rect)
            }
            .buttonStyle(.lumenBare)
            .lumenDisabledFade(isEnabled)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isToggle)
            .accessibilityValue(configuration.isOn ? lumenLocalized(String(localized: "On", bundle: .module, comment: "Forms text.")) : lumenLocalized(String(localized: "Off", bundle: .module, comment: "Forms text.")))
        }
    }
}

public extension ToggleStyle where Self == LumenCheckboxStyle {
    static var lumenCheckbox: LumenCheckboxStyle { LumenCheckboxStyle() }
}

// MARK: Number field

/// The value grid shared by number fields and sliders: steps counted from the range's lower bound,
/// then clamped to the range, so a field, a track and a typed value all land on the same values.
enum LumenStepping {
    /// `raw` on the grid `lowerBound + n × step`, clamped to `range`; `raw` clamped when there's no step.
    static func snapped(_ raw: Double, in range: ClosedRange<Double>, step: Double?) -> Double {
        guard let step, step > 0 else { return min(max(raw, range.lowerBound), range.upperBound) }
        let stepped = range.lowerBound + ((raw - range.lowerBound) / step).rounded() * step
        return min(max(stepped, range.lowerBound), range.upperBound)
    }

    /// The whole-number grid, in integer arithmetic: exact across all of `Int`, and never traps.
    static func snapped(_ raw: Int, in range: ClosedRange<Int>, step: Int) -> Int {
        let clamped = min(max(raw, range.lowerBound), range.upperBound)
        guard step > 1 else { return clamped }
        // Distances from the lower bound fit in UInt even when the Int subtraction would overflow.
        let offset = UInt(bitPattern: clamped &- range.lowerBound)
        let span = UInt(bitPattern: range.upperBound &- range.lowerBound)
        let stride = UInt(step), remainder = offset % stride
        var snapped = offset - remainder
        // Half rounds up; a step past the top clamps to the top, as the Double grid does.
        if remainder >= stride - remainder { snapped = span - snapped >= stride ? snapped + stride : span }
        return range.lowerBound &+ Int(bitPattern: snapped)
    }
}

/// Places the editor exactly as a trailing overlay, while exporting its real text baseline.
private struct NumberInputLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        subviews[0].sizeThatFits(proposal)
    }

    func explicitAlignment(of guide: VerticalAlignment, in bounds: CGRect,
                           proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGFloat? {
        guard guide == .firstTextBaseline else { return nil }
        let text = subviews[1].dimensions(in: ProposedViewSize(bounds.size))
        return (bounds.height - text.height) / 2 + text[.firstTextBaseline]
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews[0].place(at: CGPoint(x: bounds.midX, y: bounds.midY), anchor: .center,
                          proposal: ProposedViewSize(bounds.size))
        subviews[1].place(at: CGPoint(x: bounds.maxX, y: bounds.midY), anchor: .trailing,
                          proposal: ProposedViewSize(bounds.size))
    }
}

/// Chooses the same inline/stacked unit arrangement without losing the editor's baseline in
/// ViewThatFits. Measurement and placement use the same proposal, including wrapped units.
private struct NumberFieldUnitLayout: Layout {
    let spacing: CGFloat
    /// Between the number and a unit under it.
    var lineSpacing: CGFloat = 0
    var canStack = true

    private func arrangement(_ subviews: Subviews, width: CGFloat?) -> (number: CGSize, unit: CGSize, inline: Bool) {
        let number = subviews[0].sizeThatFits(.unspecified)
        let idealUnit = subviews[1].sizeThatFits(.unspecified)
        let inline = !canStack || number.width + spacing + idealUnit.width <= (width ?? .infinity)
        let unit = inline ? idealUnit : subviews[1].sizeThatFits(ProposedViewSize(width: width, height: nil))
        return (number, unit, inline)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let a = arrangement(subviews, width: proposal.width)
        return a.inline
            ? CGSize(width: a.number.width + spacing + a.unit.width, height: max(a.number.height, a.unit.height))
            : CGSize(width: max(a.number.width, a.unit.width), height: a.number.height + lineSpacing + a.unit.height)
    }

    func explicitAlignment(of guide: VerticalAlignment, in bounds: CGRect,
                           proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGFloat? {
        guard guide == .firstTextBaseline else { return nil }
        let a = arrangement(subviews, width: bounds.width)
        let baseline = subviews[0].dimensions(in: ProposedViewSize(a.number))[.firstTextBaseline]
        return baseline + (a.inline ? (bounds.height - a.number.height) / 2 : 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let a = arrangement(subviews, width: bounds.width)
        subviews[0].place(at: CGPoint(x: bounds.minX, y: a.inline ? bounds.midY : bounds.minY),
                          anchor: a.inline ? .leading : .topLeading, proposal: ProposedViewSize(a.number))
        subviews[1].place(at: CGPoint(x: a.inline ? bounds.minX + a.number.width + spacing : bounds.minX,
                                      y: a.inline ? bounds.midY : bounds.minY + a.number.height + lineSpacing),
                          anchor: a.inline ? .leading : .topLeading, proposal: ProposedViewSize(a.unit))
    }
}

/// A number with a stepper and its unit: type a value or step it, clamped to `range`
/// and rounded to `step` (counted from the range's lower bound, as `LumenSlider` counts).
/// "1.5 × font size", "500 KB/s", "5 files".
public struct LumenNumberField: View {
    /// How the value is read, set and stepped: in `Double`, or exactly in `Int` for whole numbers.
    private let model: Model
    private let unit: String?
    private let width: CGFloat
    private var automaticWidth = false

    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics
    @Environment(\.lumenRendersOffscreen) private var rendersOffscreen
    @Environment(\.isEnabled) private var isEnabled
    @State private var draft = LumenFieldDraft()
    @FocusState private var focused: Bool

    /// - Parameters:
    ///   - fractionDigits: decimals shown; 0 for whole numbers.
    ///   - unit: shown after the stepper, in quiet text.
    public init(value: Binding<Double>, in range: ClosedRange<Double>, step: Double = 1, fractionDigits: Int = 0,
                unit: String? = nil, width: CGFloat = 52) {
        let formatted = { (number: Double) in number.formatted(.number.precision(.fractionLength(fractionDigits)).grouping(.never)) }
        model = Model(
            text: { formatted(value.wrappedValue) },
            widthSamples: { [formatted(range.lowerBound), formatted(range.upperBound), formatted(value.wrappedValue)] },
            commit: { text in
                if let parsed = Self.normalized(LumenNumberText.double(text), range: range, step: step) { value.wrappedValue = parsed }
            },
            nudge: { direction, typed in
                let start = Self.start(typed, else: value.wrappedValue, range: range, step: step)
                value.wrappedValue = Self.normalized(start + Double(direction) * step, range: range, step: step) ?? value.wrappedValue
            },
            atLowerBound: { Self.start($0, else: value.wrappedValue, range: range, step: step) <= range.lowerBound },
            atUpperBound: { Self.start($0, else: value.wrappedValue, range: range, step: step) >= range.upperBound })
        self.unit = unit
        self.width = width
    }

    /// Whole numbers, in integer arithmetic: exact across all of `Int` (no trip through `Double`).
    public init(value: Binding<Int>, in range: ClosedRange<Int>, step: Int = 1, unit: String? = nil, width: CGFloat = 52) {
        model = Model(
            text: { String(value.wrappedValue) },
            widthSamples: { [String(range.lowerBound), String(range.upperBound), String(value.wrappedValue)] },
            commit: { text in
                if let parsed = Self.normalized(text, range: range, step: step) { value.wrappedValue = parsed }
            },
            nudge: { direction, typed in
                let start = Self.start(typed, else: value.wrappedValue, range: range, step: step)
                value.wrappedValue = Self.nudged(start, by: direction, range: range, step: step)
            },
            atLowerBound: { Self.start($0, else: value.wrappedValue, range: range, step: step) <= range.lowerBound },
            atUpperBound: { Self.start($0, else: value.wrappedValue, range: range, step: step) >= range.upperBound })
        self.unit = unit
        self.width = width
    }

    /// Sizes the field from the formatted range and current value in the resolved body font.
    public init(value: Binding<Double>, in range: ClosedRange<Double>, step: Double = 1, fractionDigits: Int = 0,
                unit: String? = nil) {
        self.init(value: value, in: range, step: step, fractionDigits: fractionDigits, unit: unit, width: 52)
        automaticWidth = true
    }

    /// Sizes whole numbers automatically; passing `width` retains an exact host-supplied width.
    public init(value: Binding<Int>, in range: ClosedRange<Int>, step: Int = 1, unit: String? = nil) {
        self.init(value: value, in: range, step: step, unit: unit, width: 52)
        automaticWidth = true
    }

    /// A grouped whole-number field with space reserved for at least `minimumDigits` digits.
    /// Existing initializers retain their ungrouped representation and width behavior.
    public init(value: Binding<Int>, in range: ClosedRange<Int>, step: Int,
                unit: String, minimumDigits: Int, usesGrouping: Bool) {
        let format = IntegerFormatStyle<Int>.number.grouping(usesGrouping ? .automatic : .never)
        let formatted = { (number: Int) in number.formatted(format) }
        let digits = min(18, max(1, minimumDigits))
        let sample = Int(String(repeating: "9", count: digits)) ?? Int.max
        model = Model(
            text: { formatted(value.wrappedValue) },
            widthSamples: { [formatted(range.lowerBound), formatted(range.upperBound),
                             formatted(value.wrappedValue), formatted(sample)] },
            commit: { text in
                if let parsed = Self.normalized(text, range: range, step: step) {
                    value.wrappedValue = parsed
                }
            },
            nudge: { direction, typed in
                let start = Self.start(typed, else: value.wrappedValue, range: range, step: step)
                value.wrappedValue = Self.nudged(start, by: direction, range: range, step: step)
            },
            atLowerBound: { Self.start($0, else: value.wrappedValue, range: range, step: step) <= range.lowerBound },
            atUpperBound: { Self.start($0, else: value.wrappedValue, range: range, step: step) >= range.upperBound })
        self.unit = unit
        width = 52
        automaticWidth = true
    }

    /// `raw` clamped to the range and rounded to the step; `nil` when it isn't a number.
    static func normalized(_ raw: Double?, range: ClosedRange<Double>, step: Double) -> Double? {
        guard let raw, raw.isFinite else { return nil }
        return LumenStepping.snapped(raw, in: range, step: step)
    }

    /// Typed text as a whole number in `range` on the step; a typed fraction rounds. `nil` when it
    /// isn't a number.
    static func normalized(_ text: String, range: ClosedRange<Int>, step: Int, locale: Locale = .current) -> Int? {
        guard let plain = LumenNumberText.plain(text, locale: locale) else { return nil }
        if let whole = Int(plain) { return LumenStepping.snapped(whole, in: range, step: step) }
        guard let number = Double(plain), number.isFinite else { return nil }
        // Past ±2⁶³ there is no Int to convert to: those are the range's ends.
        let whole: Int = number >= 0x1p63 ? .max : number < -0x1p63 ? .min : Int(number.rounded())
        return LumenStepping.snapped(whole, in: range, step: step)
    }

    /// `value` one step up (`direction` 1) or down (-1), on the grid and in the range; never overflows.
    static func nudged(_ value: Int, by direction: Int, range: ClosedRange<Int>, step: Int) -> Int {
        let (moved, overflow) = value.addingReportingOverflow(direction * max(step, 1))
        return LumenStepping.snapped(overflow ? (direction > 0 ? .max : .min) : moved, in: range, step: step)
    }

    /// Where a step starts: the number typed but not yet applied, else the value itself.
    private static func start(_ typed: String?, else value: Double, range: ClosedRange<Double>, step: Double) -> Double {
        typed.flatMap { normalized(LumenNumberText.double($0), range: range, step: step) } ?? value
    }

    private static func start(_ typed: String?, else value: Int, range: ClosedRange<Int>, step: Int) -> Int {
        typed.flatMap { normalized($0, range: range, step: step) } ?? value
    }

    private struct Model {
        let text: () -> String
        let widthSamples: () -> [String]
        let commit: (String) -> Void
        /// Steps from the text being edited when there is some, so a typed number isn't lost.
        let nudge: (Int, String?) -> Void
        let atLowerBound: (String?) -> Bool
        let atUpperBound: (String?) -> Bool
    }

    private func commit() {
        if let edited = draft.editedNumber() { model.commit(edited) }
        draft.reset(to: model.text())
    }

    private func nudge(_ direction: Int) {
        model.nudge(direction, draft.editedNumber())
        draft.reset(to: model.text())
    }

    public var body: some View {
        Group {
            if let unit {
                // As far from the stepper as a label stands from its field.
                NumberFieldUnitLayout(spacing: metrics.spacing.s3, lineSpacing: metrics.spacing.s1) {
                    numberAndStepper
                    unitLabel(unit).fixedSize(horizontal: false, vertical: true)
                }
            } else {
                numberAndStepper
            }
        }
        .lumenDisabledFade(isEnabled)
        .onChange(of: model.text(), initial: true) { _, new in draft.follow(new) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(unit ?? lumenLocalized(String(localized: "Value", bundle: .module, comment: "Forms text.")))
        .accessibilityValue(model.text())
        .accessibilityAdjustableAction { direction in nudge(direction == .increment ? 1 : -1) }
    }

    private func unitLabel(_ unit: String) -> some View {
        Text(unit).font(metrics.typography.caption).foregroundStyle(palette[.fgTertiary])
    }

    private var numberAndStepper: some View {
        NumberFieldUnitLayout(spacing: metrics.spacing.s1, canStack: false) {
            NumberInputLayout {
                ZStack {
                    ForEach(Array(model.widthSamples().enumerated()), id: \.offset) { _, sample in
                        Text(sample).fixedSize().hidden()
                    }
                }
                .font(metrics.typography.body.monospacedDigit())
                .padding(.horizontal, metrics.layout.fieldInset)
                .frame(minWidth: automaticWidth ? 52 * growth : width,
                       maxWidth: automaticWidth ? nil : width)
                .frame(height: metrics.layout.controlHeight)
                numberInput
                    .font(metrics.typography.body.monospacedDigit())
                    .foregroundStyle(palette[.fgPrimary])
                    .padding(.horizontal, metrics.layout.fieldInset)
            }
            .lumenChrome(.field, focused: focused)
            // The stepper is a pop-up-style plate with a hairline between its halves, so it reads as
            // one control with two ends rather than two bare chevrons.
            VStack(spacing: 0) {
                stepButton("chevron.up", lumenLocalized(String(localized: "Increase", bundle: .module, comment: "Forms text."))) { nudge(1) }.disabled(model.atUpperBound(draft.editedNumber()))
                Rectangle().fill(palette[.borderSubtle]).frame(height: metrics.stroke.hairline).padding(.horizontal, 3)
                stepButton("chevron.down", lumenLocalized(String(localized: "Decrease", bundle: .module, comment: "Forms text."))) { nudge(-1) }.disabled(model.atLowerBound(draft.editedNumber()))
            }
            .frame(width: Self.stepperWidth, height: metrics.layout.controlHeight)
            .lumenChrome(.popUp)
        }
    }

    private var growth: CGFloat { max(1, metrics.layout.controlHeight / LumenMetrics.standard.layout.controlHeight) }

    @ViewBuilder private var numberInput: some View {
        if rendersOffscreen {
            Text(model.text())
        } else {
            TextField("", text: $draft.text)
                .lumenFieldStyle(.plain)
                .multilineTextAlignment(.trailing)
                .focused($focused)
                .onSubmit(commit)
                .onChange(of: focused) { _, isFocused in if !isFocused { commit() } }
                .onKeyPress(.upArrow) { nudge(1); return .handled }
                .onKeyPress(.downArrow) { nudge(-1); return .handled }
        }
    }

    static let stepperWidth: CGFloat = 15

    private func stepButton(_ symbol: String, _ title: String, action: @escaping () -> Void) -> some View {
        StepButton(symbol: symbol, title: title, action: action)
    }

    /// One half of the stepper: dims on its own when it can't step further.
    struct StepButton: View {
        let symbol: String
        let title: String
        let action: () -> Void
        @Environment(\.lumenPalette) private var palette
        @Environment(\.lumenMetrics) private var metrics
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            Button(action: action) {
                LumenSymbol(symbol).font(.system(size: metrics.layout.disclosureGlyph - 1, weight: .bold)).foregroundStyle(palette[.fgSecondary])
                    // Each half is half the control height, so the pair is one control-height hit area.
                    .frame(width: LumenNumberField.stepperWidth, height: max(metrics.layout.controlHeight, metrics.layout.minimumHitTarget) / 2 - 1)
                    .contentShape(.rect)
            }
            .buttonStyle(.lumenBare)
            .lumenDisabledFade(isEnabled)
            .help(title)
        }
    }
}

// MARK: Sentences

/// Lays children out leading to trailing, wrapping to a new line when the next one doesn't fit, with
/// baselines aligned on each line. For sentence controls and tag clouds. With `alignsColumns`, every
/// child takes a cell as wide as the widest, so wrapped lines share their columns (a set of actions
/// reads as a table, not a ragged sentence).
public struct LumenFlowLayout: Layout {
    public var spacing: CGFloat
    public var lineSpacing: CGFloat
    public var alignsColumns: Bool

    /// Spacing only, without column alignment. Kept so existing callers stay source- and API-compatible.
    public init(spacing: CGFloat = 6, lineSpacing: CGFloat = 6) {
        self.init(spacing: spacing, lineSpacing: lineSpacing, alignsColumns: false)
    }

    public init(spacing: CGFloat = 6, lineSpacing: CGFloat = 6, alignsColumns: Bool) {
        self.spacing = spacing
        self.lineSpacing = lineSpacing
        self.alignsColumns = alignsColumns
    }

    /// The shared cell width when `alignsColumns`: the widest child, capped to the line.
    private func cellWidth(_ subviews: Subviews, width: CGFloat) -> CGFloat? {
        guard alignsColumns else { return nil }
        let widest = subviews.map { $0.sizeThatFits(.unspecified).width }.max() ?? 0
        return width.isFinite ? min(widest, width) : widest
    }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let lines = arrange(subviews, width: proposal.width ?? .infinity)
        let height = lines.reduce(0) { $0 + $1.height } + CGFloat(max(lines.count - 1, 0)) * lineSpacing
        // The true widest line: children are fitted to the line, so this exceeds the proposal only
        // when one can't shrink (a fixed-size word), and the column-overflow check then sees it.
        let width = lines.map(\.width).max() ?? 0
        return CGSize(width: width, height: height)
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        let cell = cellWidth(subviews, width: bounds.width)
        for line in arrange(subviews, width: bounds.width) {
            var x = bounds.minX
            for index in line.indices {
                let fitted = Self.proposal(for: subviews[index], width: bounds.width)
                let size = subviews[index].sizeThatFits(fitted)
                let baseline = subviews[index].dimensions(in: fitted)[VerticalAlignment.firstTextBaseline]
                subviews[index].place(at: CGPoint(x: x, y: y + line.baseline - baseline), proposal: ProposedViewSize(size))
                x += (cell ?? size.width) + spacing
            }
            y += line.height + lineSpacing
        }
    }

    /// A child at its ideal size, or at the line's width when it's wider than a whole line: it then
    /// wraps or truncates inside the layout instead of running past its edge unseen.
    private static func proposal(for subview: LayoutSubview, width: CGFloat) -> ProposedViewSize {
        let ideal = subview.sizeThatFits(.unspecified)
        return ideal.width > width && width.isFinite ? ProposedViewSize(width: width, height: nil) : .unspecified
    }

    private struct Line { var indices: [Int] = []; var width: CGFloat = 0; var height: CGFloat = 0; var baseline: CGFloat = 0 }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> [Line] {
        var lines: [Line] = []
        var line = Line()
        var descent: CGFloat = 0
        let cell = cellWidth(subviews, width: width)
        for index in subviews.indices {
            let fitted = Self.proposal(for: subviews[index], width: width)
            let size = subviews[index].sizeThatFits(fitted)
            let baseline = subviews[index].dimensions(in: fitted)[VerticalAlignment.firstTextBaseline]
            let itemWidth = cell ?? size.width
            let added = line.indices.isEmpty ? itemWidth : line.width + spacing + itemWidth
            if added > width, !line.indices.isEmpty {
                lines.append(line)
                line = Line()
                descent = 0
            }
            line.width = line.indices.isEmpty ? itemWidth : line.width + spacing + itemWidth
            line.indices.append(index)
            line.baseline = max(line.baseline, baseline)
            descent = max(descent, size.height - baseline)
            line.height = line.baseline + descent
        }
        if !line.indices.isEmpty { lines.append(line) }
        return lines
    }
}

/// A setting phrased as a sentence with its controls inline (such as "☐ Limit uploads to [500] KB/s" or
/// "[Show] sidebar [Current]"). With `isOn`, a checkbox leads and the rest dims until it's on. Words
/// and controls wrap as one sentence in a narrow pane.
public struct LumenSentenceRow<Content: View>: View {
    private let isOn: Binding<Bool>?
    private let label: String
    private let content: Content

    @Environment(\.lumenMetrics) private var metrics

    /// - Parameters:
    ///   - isOn: the leading checkbox, which enables the rest; `nil` for none.
    ///   - label: what VoiceOver reads for the checkbox.
    public init(isOn: Binding<Bool>? = nil, label: String = "", @ViewBuilder content: () -> Content) {
        self.isOn = isOn
        self.label = label
        self.content = content()
    }

    public var body: some View {
        // The checkbox's own box-to-label gap (s3), so the sentence starts where checkbox labels do.
        HStack(alignment: .firstTextBaseline, spacing: metrics.spacing.s3) {
            if let isOn {
                // The sentence is the label: an empty one here, so the words don't repeat.
                // The stack's s3 is the whole gap: an extra 2 pt would put the words right of a plain
                // checkbox's label and of a dependent group's rows.
                Toggle(isOn: isOn) { EmptyView() }.toggleStyle(.lumenCheckbox)
                    .accessibilityLabel(label)
            }
            // Only the sentence dims while off; its checkbox, the one way to turn it on, stays at
            // full strength. Controls inside count this fade toward their own, so they don't dim twice.
            LumenFlowLayout(spacing: metrics.spacing.s2) { content }
                .font(metrics.typography.body)
                .disabled(!(isOn?.wrappedValue ?? true))
                .lumenDisabledFade(isOn?.wrappedValue ?? true)
        }
        .padding(.vertical, metrics.spacing.s1)
    }
}

/// A word in a `LumenSentenceRow`, in the pane's text color.
public struct LumenSentenceText: View {
    private let text: String
    @Environment(\.lumenPalette) private var palette
    public init(_ text: String) { self.text = text }
    public var body: some View { Text(text).foregroundStyle(palette[.fgPrimary]).fixedSize(horizontal: false, vertical: true) }
}

/// Settings that only apply when another is on, indented under it and dimmed while it's off (such as
/// "Hanging indent" under "Soft-wrap lines").
public struct LumenDependentGroup<Content: View>: View {
    private let isEnabled: Bool
    private let content: Content
    @Environment(\.lumenMetrics) private var metrics

    public init(enabled isEnabled: Bool, @ViewBuilder content: () -> Content) {
        self.isEnabled = isEnabled
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: metrics.spacing.s2) { content }
            .padding(.leading, metrics.layout.toggleIndicator + metrics.spacing.s3)
            .disabled(!isEnabled)
            .lumenDisabledFade(isEnabled)   // controls inside count this toward their own fade
    }
}

// MARK: Checkbox grid

/// One checkbox in a `LumenCheckboxGrid`.
public struct LumenCheckboxItem: Identifiable {
    public let id: String
    public let title: String
    public let isOn: Binding<Bool>

    public init(_ title: String, isOn: Binding<Bool>) {
        self.init(id: title, title, isOn: isOn)
    }

    /// A checkbox with an identifier of its own, which stays the same when the title is renamed or translated.
    public init(id: String, _ title: String, isOn: Binding<Bool>) {
        self.id = id
        self.title = title
        self.isOn = isOn
    }
}

/// Checkboxes in columns under one label (such as "Show: ☑ Line numbers ☑ Minimap …"), filling down
/// each column first, as in a sentence read top to bottom.
public struct LumenCheckboxGrid: View {
    private let items: [LumenCheckboxItem]
    private let columns: Int
    @Environment(\.lumenMetrics) private var metrics

    public init(_ items: [LumenCheckboxItem], columns: Int = 2) {
        self.items = items
        self.columns = max(columns, 1)
    }

    public var body: some View {
        let perColumn = Int((Double(items.count) / Double(columns)).rounded(.up))
        HStack(alignment: .top, spacing: metrics.spacing.s6) {
            ForEach(0..<columns, id: \.self) { column in
                VStack(alignment: .leading, spacing: metrics.spacing.s2) {
                    ForEach(distinct: items.dropFirst(column * perColumn).prefix(perColumn)) { item in
                        Toggle(item.title, isOn: item.isOn).toggleStyle(.lumenCheckbox).font(metrics.typography.body)
                    }
                }
            }
        }
    }
}

// MARK: Inherited values

/// A choice that can follow a default set elsewhere (such as "Global Default (HTML)", "Default
/// (Hide)"): `nil` follows the default, which the menu names; choosing a value overrides it.
public struct LumenInheritedPicker<Value: Hashable>: View {
    @Binding private var selection: Value?
    private let options: [Value]
    private let inherited: Value
    private let defaultLabel: String
    private let title: (Value) -> String

    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics
    @Environment(\.lumenRendersOffscreen) private var rendersOffscreen

    /// - Parameters:
    ///   - inherited: the value the default currently has, named in its menu item.
    ///   - defaultLabel: "Default" or "Global Default".
    public init(selection: Binding<Value?>, options: [Value], inherited: Value, defaultLabel: String = LumenCoreDefaultStrings.defaultLabel,
                title: @escaping (Value) -> String) {
        _selection = selection
        self.options = options
        self.inherited = inherited
        self.defaultLabel = defaultLabel
        self.title = title
    }

    /// "Default (HTML)" for the inherited choice, otherwise the value's title.
    static func label(for selection: Value?, inherited: Value, defaultLabel: String, title: (Value) -> String) -> String {
        selection.map(title) ?? "\(defaultLabel) (\(title(inherited)))"
    }

    public var body: some View {
        let label = HStack(spacing: metrics.spacing.s1) {
            Text(Self.label(for: selection, inherited: inherited, defaultLabel: defaultLabel, title: title))
                // The inherited value reads quieter by color alone: no italic, which nothing else uses
                // in a control and which read as disabled inside a sentence.
                .foregroundStyle(palette[selection == nil ? .fgSecondary : .fgPrimary])
            LumenSymbol("chevron.up.chevron.down").font(.system(size: metrics.layout.disclosureGlyph, weight: .bold)).foregroundStyle(palette[.fgTertiary])
                .lumenBesideTitle()
                .accessibilityHidden(true)
        }
        .font(metrics.typography.body)
        .padding(.horizontal, metrics.spacing.s4)
        .frame(height: metrics.layout.controlHeight)
        .lumenChrome(.popUp)
        LumenMenuButton(help: selection == nil ? lumenLocalized(String(localized: "Following the default", bundle: .module, comment: "Forms text.")) : lumenLocalized(String(localized: "Overrides the default (%@)", defaultValue: "Overrides the default (\(title(inherited)))", bundle: .module, comment: "Forms text. Values identify the item or count described."))) {
            Button("\(defaultLabel) (\(title(inherited)))") { selection = nil }
            Divider()
            ForEach(options, id: \.self) { option in Button(title(option)) { selection = option } }
        } label: { label }
    }
}

// MARK: Cards

/// A rounded card of settings rows with hairlines between them.
public struct LumenSettingsCard<Content: View>: View {
    private let content: Content
    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics

    public init(@ViewBuilder content: () -> Content) { self.content = content() }

    public var body: some View {
        Group {
            VStack(alignment: .leading, spacing: 0) {
                Group(subviews: content) { rows in
                    ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                        row.padding(.horizontal, metrics.spacing.s4).padding(.vertical, metrics.spacing.s3)
                        if index < rows.count - 1 {
                            Rectangle().fill(palette[.borderSubtle]).frame(height: metrics.stroke.hairline).padding(.horizontal, metrics.spacing.s4)
                        }
                    }
                }
            }
        }
        .lumenRaisedGround()
        .background(palette[.bgElevated], in: .rect(cornerRadius: metrics.radius.lg, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: metrics.radius.lg, style: .continuous).strokeBorder(palette[.borderSubtle], lineWidth: metrics.stroke.hairline)
        }
    }
}

/// A round "?" that opens a short explanation in a popover.
public struct LumenHelpButton: View {
    private let message: String
    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics
    @State private var showing = false

    public init(_ message: String) { self.message = message }

    public var body: some View {
        Button { showing.toggle() } label: {
            Text("?").font(.system(size: metrics.iconSize.small, weight: .bold, design: .rounded)).foregroundStyle(palette[.fgSecondary])
                .frame(width: 20 * metrics.floatingTextGrowth, height: 20 * metrics.floatingTextGrowth)
                .background(palette[.bgElevated], in: .circle)
                .overlay { Circle().strokeBorder(palette[.borderDefault], lineWidth: metrics.stroke.hairline) }
                // A 20 pt disc in a 24 pt hit area (PRINCIPLES §7).
                .frame(width: metrics.layout.minimumHitTarget, height: metrics.layout.minimumHitTarget)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .lumenIconOnlyControl(lumenLocalized(String(localized: "Help", bundle: .module, comment: "Forms label.")))
        .popover(isPresented: $showing) {
            let growth = max(1, metrics.layout.controlHeight / LumenMetrics.standard.layout.controlHeight)
            ViewThatFits(in: .vertical) {
                helpContent
                ScrollView { helpContent }
            }
            .frame(width: 260 * growth + 2 * metrics.spacing.s6)
            .frame(maxHeight: 480 * growth)
            .lumenRaisedGround()
        }
        .help(message)
        .accessibilityLabel(lumenLocalized(String(localized: "Help", bundle: .module, comment: "Forms label.")))
        .accessibilityHint(message)
    }

    private var helpContent: some View {
        Text(message).font(metrics.typography.callout).foregroundStyle(palette[.fgPrimary])
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(metrics.spacing.s6)
    }
}

/// An integration's state (a language server, a tool): found, missing or running.
public struct LumenIntegrationStatus: Hashable, Sendable {
    public let title: String
    public let tone: LumenToken

    public init(_ title: String, tone: LumenToken = .fgTertiary) {
        self.title = title
        self.tone = tone
    }

    public static let notFound = LumenIntegrationStatus(lumenLocalized(String(localized: "Not Found", bundle: .module, comment: "Forms text.")), tone: .fgTertiary)
    public static let running = LumenIntegrationStatus(lumenLocalized(String(localized: "Running", bundle: .module, comment: "Forms text.")), tone: .statusSuccess)
}

/// One integration in a settings card, such as a language server: a switch, its name and a line about
/// it, then its status, a refresh button and an info button.
public struct LumenIntegrationRow: View {
    @Binding private var isOn: Bool
    private let name: String
    private let detail: String?
    private let status: LumenIntegrationStatus
    private let onRefresh: (() -> Void)?
    private let onInfo: (() -> Void)?

    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics

    /// - Parameters:
    ///   - isOn: whether the integration is enabled.
    ///   - detail: a second line under the name.
    ///   - status: shown at the trailing edge ("Not Found", "Running").
    public init(isOn: Binding<Bool>, name: String, detail: String? = nil, status: LumenIntegrationStatus,
                onRefresh: (() -> Void)? = nil, onInfo: (() -> Void)? = nil) {
        _isOn = isOn
        self.name = name
        self.detail = detail
        self.status = status
        self.onRefresh = onRefresh
        self.onInfo = onInfo
    }

    public var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: metrics.spacing.s3) {
                identity.fixedSize(horizontal: true, vertical: false)
                Spacer(minLength: metrics.spacing.s2)
                accessories
            }
            VStack(alignment: .leading, spacing: metrics.spacing.s3) {
                identity
                accessories
            }
        }
        // A trailing icon button's glyph, not its 24 pt hover tile, meets the card's inset.
        .padding(.trailing, onInfo != nil || onRefresh != nil
                 ? -(metrics.layout.minimumHitTarget - metrics.layout.toolbarGlyphSize) / 2 : 0)
        .accessibilityElement(children: .contain)
    }

    private var identity: some View {
        HStack(spacing: metrics.spacing.s3) {
            LumenSwitch(isOn: $isOn, label: name)
            VStack(alignment: .leading, spacing: metrics.spacing.s1) {
                Text(name).font(metrics.typography.callout.weight(.medium)).foregroundStyle(palette[.fgPrimary])
                    .fixedSize(horizontal: false, vertical: true)
                    .lumenNeverTruncates(name)
                if let detail {
                    Text(detail).font(metrics.typography.caption).foregroundStyle(palette[.fgTertiary])
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .layoutPriority(1)
        }
    }

    private var accessories: some View {
        HStack(spacing: metrics.spacing.s3) {
            Text(status.title).font(metrics.typography.caption).foregroundStyle(palette[status.tone])
                .fixedSize(horizontal: false, vertical: true)
            if let onRefresh {
                Button(lumenLocalized(String(localized: "Check Again", bundle: .module, comment: "Forms label.")), systemImage: "arrow.clockwise", action: onRefresh)
                    .labelStyle(.iconOnly).buttonStyle(.lumenPanelIcon).help(lumenLocalized(String(localized: "Check again", bundle: .module, comment: "Forms help text.")))
                    .lumenIconOnlyControl(lumenLocalized(String(localized: "Check Again", bundle: .module, comment: "Forms label.")))
            }
            if let onInfo {
                LumenInlineDivider()
                Button(lumenLocalized(String(localized: "Info", bundle: .module, comment: "Forms label.")), systemImage: "info.circle", action: onInfo)
                    .labelStyle(.iconOnly).buttonStyle(.lumenPanelIcon).help(lumenLocalized(String(localized: "About %@", defaultValue: "About \(name)", bundle: .module, comment: "Forms help text. Values identify the item or count described.")))
                    .lumenIconOnlyControl(lumenLocalized(String(localized: "Info", bundle: .module, comment: "Forms label.")))
            }
        }
    }
}

/// A switch drawn in the theme: the filled accent (`accent.filled`) track when on, a
/// `border.control` edge when off. Drawn from tokens, with no shadow (§7: the one shadow is
/// `LumenElevation`). It shows no text: its label names it for VoiceOver and Voice Control, so put the
/// words beside it, as a settings row does.
public struct LumenSwitch: View {
    @Binding private var isOn: Bool
    private let label: String
    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled

    public init(isOn: Binding<Bool>, label: String) {
        _isOn = isOn
        self.label = label
    }

    public var body: some View {
        Button {
            LumenMotion.perform(.control, metrics: metrics.motion, reduceMotion: reduceMotion) { isOn.toggle() }
        } label: {
            let height = metrics.layout.switchHeight
            Capsule()
                .fill(isOn ? palette[.accentFilled] : palette[.bgInset])
                .overlay { Capsule(style: .circular).strokeBorder(palette[.borderControl], lineWidth: isOn ? 0 : metrics.stroke.hairline) }
                .overlay(alignment: isOn ? .trailing : .leading) {
                    // On: the filled accent's own foreground (white). Off: a raised knob with a control edge.
                    Circle().fill(palette[isOn ? .accentFilledForeground : .bgElevated])
                        .overlay { Circle().strokeBorder(palette[.borderControl], lineWidth: isOn ? 0 : metrics.stroke.hairline) }
                        .padding(2)
                }
                .frame(width: (height * 1.75).rounded(), height: height)
                // The 17 pt capsule in a 24 pt tall hit area (PRINCIPLES §7).
                .frame(minWidth: metrics.layout.minimumHitTarget, minHeight: metrics.layout.minimumHitTarget)
                .contentShape(.rect)
        }
        .buttonStyle(.lumenBare)
        .lumenIconOnlyControl(lumenLocalized(String(localized: "Switch", bundle: .module, comment: "Forms label.")))
        .lumenDisabledFade(isEnabled)
        .accessibilityLabel(label)
        .accessibilityValue(isOn ? lumenLocalized(String(localized: "On", bundle: .module, comment: "Forms text.")) : lumenLocalized(String(localized: "Off", bundle: .module, comment: "Forms text.")))
        .accessibilityAddTraits(.isToggle)
    }
}

// MARK: List editor

/// An editable list of short strings (ignored-file patterns, registries): each row selectable with ×
/// on hover to remove, and an inline Add row at the end. Return in the Add row, or
/// leaving it, adds; blanks are refused, and Return on a duplicate selects the row that's already there. A list
/// that comes with the same string twice shows both, and removing one leaves the other.
public struct LumenListEditor: View {
    @Binding private var items: [String]
    private let addPrompt: String
    private let monospaced: Bool
    private let minHeight: CGFloat

    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenDensity) private var density
    @Environment(\.lumenMetrics) private var metrics
    @Environment(\.lumenCodeFont) private var codeFont
    @Environment(\.lumenRendersOffscreen) private var rendersOffscreen
    @State private var draft = ""
    @State private var hovered: Row?
    @State private var selection: Row?
    @FocusState private var listFocused: Bool
    @FocusState private var addFocused: Bool

    /// - Parameters:
    ///   - addPrompt: the placeholder of the add row at the bottom.
    ///   - monospaced: use the code font, for patterns and paths.
    ///   - minHeight: the least height of the list.
    public init(items: Binding<[String]>, addPrompt: String = LumenCoreDefaultStrings.add, monospaced: Bool = false, minHeight: CGFloat = 96) {
        _items = items
        self.addPrompt = addPrompt
        self.monospaced = monospaced
        self.minHeight = minHeight
    }

    /// One row: its text, and which one of the rows with that text it is.
    struct Row: Hashable {
        let text: String
        var occurrence = 0
    }

    static func rows(_ items: [String]) -> [Row] {
        var seen: [String: Int] = [:]
        return items.map { item in
            defer { seen[item, default: 0] += 1 }
            return Row(text: item, occurrence: seen[item, default: 0])
        }
    }

    /// `items` without that one row.
    static func removing(_ row: Row, from items: [String]) -> [String] {
        var items = items
        if let index = rows(items).firstIndex(of: row) { items.remove(at: index) }
        return items
    }

    private func remove(_ row: Row) {
        items = Self.removing(row, from: items)
        if selection == row { selection = nil }
    }

    private func commitDraft(leaving: Bool = false) {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        if let updated = Self.adding(draft, to: items) {
            items = updated
            draft = ""
        } else if text.isEmpty {
            draft = ""
        } else if !leaving {
            // Already there: show where, and keep the text to correct. Not when leaving: a click on
            // another row has just selected that one.
            selection = Row(text: text)
        }
    }

    /// `items` with `draft` added, or `nil` when it's blank or already there.
    static func adding(_ draft: String, to items: [String]) -> [String]? {
        let value = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty, !items.contains(value) else { return nil }
        return items + [value]
    }

    private var font: Font { monospaced ? (codeFont ?? .standard).font(sizeDelta: -1) : metrics.typography.body }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // The rows take keyboard focus when one is clicked, so Delete removes the selection rather
            // than going to whichever field had focus.
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Self.rows(items), id: \.self) { row($0) }
            }
            .focusable(!rendersOffscreen)
            .focusEffectDisabled()
            .focused($listFocused)
            .onDeleteCommand { if let selection { remove(selection) } }
            addRow
            Spacer(minLength: 0)
        }
        .padding(.vertical, metrics.spacing.s1)
        .frame(minHeight: minHeight, alignment: .top)
        .lumenChrome(.listBox)
    }

    private func row(_ row: Row) -> some View {
        let item = row.text
        return HStack(spacing: metrics.spacing.s2) {
            Text(item).font(font).foregroundStyle(palette[.fgPrimary]).lineLimit(1).truncationMode(.middle).help(item)
            Spacer(minLength: metrics.spacing.s2)
            Button { remove(row) } label: {
                LumenSymbol("xmark.circle.fill").font(metrics.typography.caption).foregroundStyle(palette[.fgTertiary])
                    .frame(width: metrics.layout.minimumHitTarget, height: metrics.layout.minimumHitTarget).contentShape(.rect)
            }
            .buttonStyle(.plain)
            .lumenIconOnlyControl(lumenLocalized(String(localized: "Remove", bundle: .module, comment: "Forms label.")))
            .opacity(hovered == row ? 1 : 0)
            .help(lumenLocalized(String(localized: "Remove", bundle: .module, comment: "Forms help text.")))
            .accessibilityLabel(lumenLocalized(String(localized: "Remove %@", defaultValue: "Remove \(item)", bundle: .module, comment: "Forms label. Values identify the item or count described.")))
        }
        .padding(.horizontal, metrics.spacing.s3)
        .frame(minHeight: density.rowHeight(in: metrics.layout))
        // A list's selection is the quiet navigation-list one (bg.selected), not an accent tint. The
        // list box is a raised ground (bg.elevated), so hover and the inactive selection take their
        // raised roles, hover at full strength.
        .background(selection == row ? palette.raised()[listFocused || rendersOffscreen ? .bgSelected : .bgSelectedInactive]
                    : hovered == row ? palette.raised().hoverFill(metrics) : .clear)
        .contentShape(.rect)
        .onTapGesture { selection = row; listFocused = true }
        .onHover { hovered = $0 ? row : (hovered == row ? nil : hovered) }
        .contextMenu { Button(lumenLocalized(String(localized: "Remove", bundle: .module, comment: "Forms label."))) { remove(row) } }
    }

    private var addRow: some View {
        HStack(spacing: metrics.spacing.s2) {
            LumenSymbol("plus").font(metrics.typography.caption.weight(.semibold)).foregroundStyle(palette[.accent]).accessibilityHidden(true)
            if rendersOffscreen {
                Text(addPrompt).font(metrics.typography.body).foregroundStyle(palette[.fgTertiary])
                Spacer(minLength: 0)
            } else {
                TextField(addPrompt, text: $draft, prompt: Text(addPrompt).foregroundStyle(palette[.fgTertiary]))
                    .lumenFieldStyle(.plain)
                    .focused($addFocused)
                    .font(draft.isEmpty ? metrics.typography.body : font)
                    .onSubmit { commitDraft() }
                    .onChange(of: addFocused) { _, isFocused in if !isFocused { commitDraft(leaving: true) } }
                    .accessibilityLabel(addPrompt)
            }
        }
        .padding(.horizontal, metrics.spacing.s3)
        .frame(minHeight: density.rowHeight(in: metrics.layout))
        // The add row shows focus with the fields' focus edge, inside the list box.
        .overlay {
            RoundedRectangle(cornerRadius: metrics.radius.sm, style: .continuous)
                .strokeBorder(palette[.borderFocus], lineWidth: metrics.stroke.regular)
                .padding(.horizontal, metrics.spacing.s1)
                .opacity(addFocused ? 1 : 0)
        }
    }
}

// MARK: Master-detail

/// One item in a `LumenMasterDetail` list.
public struct LumenMasterItem: Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    /// Marked with a dot after its name: it has something set.
    public let isConfigured: Bool

    public init(id: String, title: String, isConfigured: Bool = false) {
        self.id = id
        self.title = title
        self.isConfigured = isConfigured
    }
}

/// A titled group of `LumenMasterItem`s.
public struct LumenMasterSection: Identifiable, Hashable, Sendable {
    public let title: String
    public let items: [LumenMasterItem]
    public var id: String { ownID ?? title }
    private let ownID: String?

    public init(_ title: String, items: [LumenMasterItem]) {
        ownID = nil
        self.title = title
        self.items = items
    }

    /// A section with an identifier of its own, which stays the same when the title is renamed or translated.
    public init(id: String, _ title: String, items: [LumenMasterItem]) {
        ownID = id
        self.title = title
        self.items = items
    }
}

/// A list beside the selected item's settings: grouped items with a dot on the configured ones,
/// and the detail filling the rest.
public struct LumenMasterDetail<Detail: View>: View {
    private let sections: [LumenMasterSection]
    @Binding private var selection: String?
    private let listWidth: CGFloat
    private var automaticListWidth = false
    private let detail: (LumenMasterItem) -> Detail

    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenDensity) private var density
    @Environment(\.lumenMetrics) private var metrics

    public init(_ sections: [LumenMasterSection], selection: Binding<String?>, listWidth: CGFloat = 200,
                @ViewBuilder detail: @escaping (LumenMasterItem) -> Detail) {
        self.sections = sections
        _selection = selection
        self.listWidth = listWidth
        self.detail = detail
    }

    /// Uses a list measure that grows with text scale. Pass `listWidth` for an exact width.
    public init(_ sections: [LumenMasterSection], selection: Binding<String?>,
                @ViewBuilder detail: @escaping (LumenMasterItem) -> Detail) {
        self.init(sections, selection: selection, listWidth: 200, detail: detail)
        automaticListWidth = true
    }

    public var body: some View {
        HStack(alignment: .top, spacing: metrics.spacing.s4) {
            // Scrolls when the items outgrow a fixed-height pane (live; offscreen draws them all).
            LumenScrollsLive {
                VStack(alignment: .leading, spacing: metrics.spacing.s1) {
                    ForEach(distinct: sections) { section in
                        Text(section.title).lumenSectionLabel()
                            .padding(.horizontal, metrics.spacing.s2 + metrics.spacing.s3).padding(.top, metrics.spacing.s3).padding(.bottom, metrics.spacing.s1)
                            .accessibilityAddTraits(.isHeader)
                        ForEach(section.items) { item in row(item) }
                    }
                }
                .padding(.bottom, metrics.spacing.s2)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(width: listWidth * (automaticListWidth ? max(1, metrics.layout.controlHeight / LumenMetrics.standard.layout.controlHeight) : 1))
            .frame(maxHeight: .infinity, alignment: .top)
            .lumenChrome(.listBox)
            Group {
                if let item = sections.flatMap(\.items).first(where: { $0.id == selection }) {
                    detail(item)
                } else {
                    LumenEmptyState(systemImage: layoutDirection == .rightToLeft ? "sidebar.right" : "sidebar.left", title: lumenLocalized(String(localized: "Nothing selected", bundle: .module, comment: "Forms text.")), message: layoutDirection == .rightToLeft
                                    ? lumenLocalized(String(localized: "Choose an item on the right.", bundle: .module, comment: "Empty master-detail instruction when the item list is on the right."))
                                    : lumenLocalized(String(localized: "Choose an item on the left.", bundle: .module, comment: "Forms text.")))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    private func row(_ item: LumenMasterItem) -> some View {
        let selected = item.id == selection
        return Button { selection = item.id } label: {
            HStack(spacing: metrics.spacing.s2) {
                Text(item.title).font(metrics.typography.body).foregroundStyle(palette[selected ? .accentFilledForeground : .fgPrimary])
                    .fixedSize(horizontal: false, vertical: true).layoutPriority(1)
                    .lumenNeverTruncates(item.title)
                Spacer(minLength: 0)
                // "Configured" is a dot after the name, not a check beside the selection (which read
                // as a selection mark).
                Circle().fill(palette[selected ? .accentFilledForeground : .accent])
                    .frame(width: metrics.layout.statusDot, height: metrics.layout.statusDot)
                    .opacity(item.isConfigured ? 1 : 0)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, metrics.spacing.s3)
            .frame(minHeight: density.rowHeight(in: metrics.layout))
            .background(selected ? palette[.accentFilled] : .clear, in: .rect(cornerRadius: metrics.radius.sm, style: .continuous))
            .padding(.horizontal, metrics.spacing.s2)   // the menus' and tables' band inset
            .contentShape(.rect)
        }
        .buttonStyle(.lumenBare)
        .accessibilityLabel(item.isConfigured ? lumenLocalized(String(localized: "%@, configured", defaultValue: "\(item.title), configured", bundle: .module, comment: "Item title followed by its configured state.")) : item.title)
        .accessibilityAddTraits(selected ? [.isSelected, .isButton] : .isButton)
    }
}
