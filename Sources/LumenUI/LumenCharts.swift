import Charts
import SwiftUI
import LumenTokens

/// One labeled chart value. Keep its identity when updating values. Labels retain input order on
/// categorical axes; `nil` series is an independent, unnamed series.
public struct LumenChartDatum: Identifiable, Hashable, Sendable {
    public let id: UUID
    public var label: String
    public var value: Double
    public var series: String?

    public init(id: UUID = UUID(), label: String, value: Double, series: String? = nil) {
        self.id = id
        self.label = label
        self.value = value
        self.series = series
    }

    var seriesKey: String { series.map { "series:\($0)" } ?? "unnamed" }
}

/// The chart pack resolved through the active palette and type ramp. Register `.chart` alongside
/// `.core` in the store's registry. Eight series colors are assigned in pack order, then repeat.
public struct LumenChartStyle: Sendable {
    public let series: [Color]
    public let grid: Color
    public let axis: Color
    public let label: Color
    public let canvas: Color
    public let axisLabelFont: Font
    public let gridStroke: StrokeStyle
    public let axisStroke: StrokeStyle

    public init(palette: LumenResolvedPalette, metrics: LumenMetrics) {
        series = LumenToken.Chart.series.map { palette[$0] }
        grid = palette[LumenToken.Chart.grid]
        axis = palette[LumenToken.Chart.axis]
        label = palette[LumenToken.Chart.label]
        canvas = palette[.bgCanvas]
        axisLabelFont = metrics.typography.caption
        gridStroke = StrokeStyle(lineWidth: metrics.stroke.hairline)
        axisStroke = StrokeStyle(lineWidth: metrics.stroke.regular)
    }
}

public extension EnvironmentValues {
    /// Always follows this subtree's active palette and metrics, including theme changes.
    var lumenChartStyle: LumenChartStyle { LumenChartStyle(palette: lumenPalette, metrics: lumenMetrics) }
}

public extension View {
    /// Apply the chart pack to any Swift Chart. Pass series names in assignment order when
    /// using `foregroundStyle(by:)`. Swift Charts remains available for custom marks and scales.
    func lumenChartStyle(series: [String] = []) -> some View {
        modifier(LumenChartStyleModifier(series: series))
    }
}

private struct LumenChartStyleModifier: ViewModifier {
    let series: [String]
    @Environment(\.lumenChartStyle) private var style

    @ViewBuilder private func scaled(_ content: Content) -> some View {
        if series.isEmpty {
            content.chartForegroundStyleScale(range: style.series)
        } else {
            content.chartForegroundStyleScale(domain: series, range: series.indices.map { style.series[$0 % style.series.count] })
        }
    }

    func body(content: Content) -> some View {
        scaled(content)
            .foregroundStyle(style.series[0])
            .chartXAxis {
                AxisMarks { _ in
                    AxisGridLine(stroke: style.gridStroke).foregroundStyle(style.grid)
                    AxisTick(stroke: style.axisStroke).foregroundStyle(style.axis)
                    AxisValueLabel().font(style.axisLabelFont).foregroundStyle(style.label)
                }
            }
            .chartYAxis {
                AxisMarks { _ in
                    // No tick: a short horizontal dash flush with a value reads as a minus sign
                    // ("-20" for 20); the grid line already marks the value.
                    AxisGridLine(stroke: style.gridStroke).foregroundStyle(style.grid)
                    AxisValueLabel().font(style.axisLabelFont).foregroundStyle(style.label)
                }
            }
            .background(style.canvas)
    }
}

/// Shared decisions used by every chart, including the empty and legend branches.
struct LumenChartPresentation {
    let data: [LumenChartDatum]
    let series: [String]
    let seriesLabels: [String]
    var isEmpty: Bool { data.isEmpty }
    var showsLegend: Bool { series.count > 1 }

    init(_ values: [LumenChartDatum]) {
        data = values.filter { $0.value.isFinite }
        var seen: Set<String> = []
        let first = data.filter { seen.insert($0.seriesKey).inserted }
        series = first.map(\.seriesKey)
        seriesLabels = first.map { $0.series ?? lumenLocalized(String(localized: "Value", bundle: .module, comment: "Charts text.")) }
    }
}

private struct LumenChartFrame<Plot: View>: View {
    let isEmpty: Bool
    let series: [String]
    let seriesLabels: [String]
    let plot: Plot
    @Environment(\.lumenChartStyle) private var style
    @Environment(\.lumenMetrics) private var metrics

    init(_ presentation: LumenChartPresentation, @ViewBuilder plot: () -> Plot) {
        isEmpty = presentation.isEmpty
        series = presentation.series
        seriesLabels = presentation.seriesLabels
        self.plot = plot()
    }

    init(isEmpty: Bool, @ViewBuilder plot: () -> Plot) {
        self.isEmpty = isEmpty
        series = []
        seriesLabels = []
        self.plot = plot()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: metrics.spacing.s3) {
            if isEmpty {
                LumenEmptyState(lumenLocalized(String(localized: "No chart data", bundle: .module, comment: "Charts text.")), message: lumenLocalized(String(localized: "Add observations to see this chart.", bundle: .module, comment: "Charts text.")), systemImage: "chart.bar")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                plot.lumenChartStyle(series: series).chartLegend(.hidden)
                if series.count > 1 {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: metrics.spacing.s4) { legendEntries }
                        VStack(alignment: .leading, spacing: metrics.spacing.s2) { legendEntries }
                    }
                }
            }
        }
        .background(style.canvas)
    }

    private var legendEntries: some View {
        ForEach(series.enumerated(), id: \.element) { index, _ in
            HStack(spacing: metrics.spacing.s2) {
                LumenSwatchStrip([style.series[index % style.series.count]])
                Text(seriesLabels[index])
                    .font(style.axisLabelFont).foregroundStyle(style.label)
                    .lumenWrapsWithoutTruncating()
            }
        }
    }
}

/// Grouped bars with category labels in input order. Nonfinite values are omitted.
public struct LumenBarChart: View {
    private let presentation: LumenChartPresentation

    public init(_ data: [LumenChartDatum]) { presentation = LumenChartPresentation(data) }

    public var body: some View {
        LumenChartFrame(presentation) {
            Chart(presentation.data) { datum in
                BarMark(x: .value(lumenLocalized(String(localized: "Label", bundle: .module, comment: "Charts text.")), datum.label), y: .value(lumenLocalized(String(localized: "Value", bundle: .module, comment: "Charts text.")), datum.value))
                    .foregroundStyle(by: .value(lumenLocalized(String(localized: "Series", bundle: .module, comment: "Charts text.")), datum.seriesKey))
                    .position(by: .value(lumenLocalized(String(localized: "Series", bundle: .module, comment: "Charts text.")), datum.seriesKey))
            }
            .lumenNumericText(value: presentation.data)
        }
    }
}

/// Lines connecting category labels in input order, with points so a lone observation is visible.
/// Use Swift Charts directly for continuous dates, numeric x axes, or other interpolation.
public struct LumenLineChart: View {
    private let presentation: LumenChartPresentation

    public init(_ data: [LumenChartDatum]) { presentation = LumenChartPresentation(data) }

    public var body: some View {
        LumenChartFrame(presentation) {
            Chart(presentation.data) { datum in
                LineMark(x: .value(lumenLocalized(String(localized: "Label", bundle: .module, comment: "Charts text.")), datum.label), y: .value(lumenLocalized(String(localized: "Value", bundle: .module, comment: "Charts text.")), datum.value))
                    .foregroundStyle(by: .value(lumenLocalized(String(localized: "Series", bundle: .module, comment: "Charts text.")), datum.seriesKey))
                PointMark(x: .value(lumenLocalized(String(localized: "Label", bundle: .module, comment: "Charts text.")), datum.label), y: .value(lumenLocalized(String(localized: "Value", bundle: .module, comment: "Charts text.")), datum.value))
                    .foregroundStyle(by: .value(lumenLocalized(String(localized: "Series", bundle: .module, comment: "Charts text.")), datum.seriesKey))
            }
            .lumenNumericText(value: presentation.data)
        }
    }
}

/// A single-series histogram of raw observations, binned and counted by Lumen.
/// Already-binned counts belong in `LumenBarChart`, with a label for each bin.
/// Nonfinite values are dropped; empty or all-nonfinite input shows `LumenEmptyState`.
public struct LumenHistogram: View {
    private let presentation: LumenHistogramPresentation

    /// Omit `binCount` for Swift Charts' automatic `NumberBins` choice. A positive count
    /// creates that many equal-width bins over the observed range. Nonpositive counts use one.
    /// Constant observations get a padded range (one bin by default) so their bar has visible width.
    public init(values: [Double], binCount: Int? = nil) {
        presentation = LumenHistogramPresentation(values: values, binCount: binCount)
    }

    public var body: some View {
        LumenChartFrame(isEmpty: presentation.isEmpty) {
            Chart(presentation.bins) { bin in
                BarMark(x: .value(lumenLocalized(String(localized: "Value", bundle: .module, comment: "Charts text.")), bin.range), y: .value(lumenLocalized(String(localized: "Count", bundle: .module, comment: "Charts text.")), bin.count),
                        // Bins touch, as a histogram's do, with a hairline between them.
                        width: .inset(0.5))
            }
            .modifier(LumenHistogramAxis(presentation: presentation))
            .lumenNumericText(value: presentation.bins.map(\.count))
        }
    }
}

/// A light tick at every bin edge, and labels centered under the edges, the first and last included.
private struct LumenHistogramAxis: ViewModifier {
    let presentation: LumenHistogramPresentation
    @Environment(\.lumenChartStyle) private var style
    @Environment(\.lumenMetrics) private var metrics
    @State private var width: CGFloat = 320

    func body(content: Content) -> some View {
        let edges = presentation.edges
        let texts = edges.map(presentation.label)
        // About the width of a digit at the axis size.
        let ink = CGFloat(texts.map(\.count).max() ?? 0) * 6.5 * metrics.floatingTextGrowth
        let labelled = LumenHistogramPresentation.labelled(edges: edges.count, width: width, labelWidth: ink + metrics.spacing.s4)
        content
            .chartXScale(domain: (edges.first ?? 0)...(edges.last ?? 1),
                         range: .plotDimension(padding: max(metrics.spacing.s4, ink / 2 - metrics.spacing.s1)))
            .chartXAxis {
                AxisMarks(values: edges) { edge in
                    AxisTick(length: metrics.spacing.s2, stroke: style.gridStroke).foregroundStyle(style.axis)
                    // A label hangs from one side of its edge; half its frame back centers it. The last
                    // one hangs from the other side, so the chart keeps room for it.
                    let last = edge.index == edge.count - 1
                    if labelled.contains(edge.index), texts.indices.contains(edge.index) {
                        AxisValueLabel(anchor: last ? .topTrailing : .topLeading, collisionResolution: .disabled,
                                       horizontalSpacing: 0, verticalSpacing: metrics.spacing.s1) {
                            Text(texts[edge.index]).font(style.axisLabelFont).foregroundStyle(style.label)
                                .fixedSize().frame(width: metrics.spacing.s10)
                                .offset(x: metrics.spacing.s10 / (last ? 2 : -2))
                        }
                    }
                }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }
}

struct LumenHistogramPresentation {
    struct Bin: Identifiable {
        let range: ChartBinRange<Double>
        let count: Int
        var id: Double { range.lowerBound }
    }

    let bins: [Bin]
    var isEmpty: Bool { bins.isEmpty }
    /// Every bin edge, the last one included.
    var edges: [Double] { bins.map(\.range.lowerBound) + (bins.last.map { [$0.range.upperBound] } ?? []) }

    /// An edge as the axis writes it, to about a hundredth of a bin.
    func label(_ edge: Double) -> String {
        let bin = bins.first.map { $0.range.upperBound - $0.range.lowerBound } ?? 1
        let digits = bin > 0 && bin.isFinite ? min(12, max(0, Int((-log10(bin)).rounded(.up)) + 2)) : 2
        return edge.formatted(.number.precision(.fractionLength(0...digits)))
    }

    /// The edges that carry a label: both ends always, and between them as many, evenly spaced, as fit.
    static func labelled(edges count: Int, width: CGFloat, labelWidth: CGFloat) -> Set<Int> {
        guard count > 1 else { return Set(0..<max(0, count)) }
        let bin = max(1, width) / CGFloat(count - 1)
        let step = max(1, Int((max(1, labelWidth) / bin).rounded(.up)))
        // The last label is always drawn, so the ones too close to it give way.
        return Set(stride(from: 0, to: count - 1, by: step).filter { $0 == 0 || count - 1 - $0 >= step }).union([count - 1])
    }

    init(values: [Double], binCount: Int? = nil) {
        let finite = values.filter(\.isFinite)
        guard let minimum = finite.min(), let maximum = finite.max() else {
            bins = []
            return
        }
        let ranges: NumberBins<Double>
        if minimum == maximum {
            // NumberBins(data:) can return no bins for a constant sample. Supply a nonzero
            // range before counting; relative padding also stays visible at large magnitudes.
            let padding = max(0.5, abs(minimum) * 0.05)
            let lower = max(-Double.greatestFiniteMagnitude, minimum - padding)
            let upper = min(Double.greatestFiniteMagnitude, maximum + padding)
            ranges = NumberBins(range: lower...upper, count: max(1, binCount ?? 1))
        } else if let binCount {
            ranges = NumberBins(range: minimum...maximum, count: max(1, binCount))
        } else {
            ranges = NumberBins(data: finite)
        }
        var counts = [Int](repeating: 0, count: ranges.count)
        for value in finite {
            // index(for:) returns endIndex at the final threshold, although the last
            // ChartBinRange includes that endpoint. Count it in the final bin.
            let index = min(ranges.index(for: value), ranges.endIndex - 1)
            counts[index] += 1
        }
        bins = ranges.indices.map { Bin(range: ranges[$0], count: counts[$0]) }
    }
}
