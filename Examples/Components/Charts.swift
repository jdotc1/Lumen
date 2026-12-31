import Charts
import LumenTokens
import LumenUI
import SwiftUI

// Charts
// Ask what you have: amounts per category (bars), amounts in an order where the change matters
// (lines) or raw measurements whose spread matters (histogram). For more, style Swift Charts.
// See also: LumenStatsCard, LumenProgressBar

// LumenBarChart
// For: Comparing amounts across a few named categories, such as orders per weekday.
// Instead: `LumenHistogram` for raw measurements; `LumenLineChart` to show a trend.
// Shown: Data & Git
struct LumenBarChartExample: View {
    @State private var orders = [
        LumenChartDatum(label: "Mon", value: 12),
        LumenChartDatum(label: "Tue", value: 18),
        LumenChartDatum(label: "Wed", value: 9)
    ]

    var body: some View {
        LumenBarChart(orders)
            .frame(height: 180)
    }
}

// LumenLineChart
// For: How an amount changes over evenly spaced, named steps such as months.
// Instead: `LumenBarChart` to compare unrelated categories; Swift Charts for real dates on the axis.
// Shown: Data & Git
struct LumenLineChartExample: View {
    @State private var photos = [
        LumenChartDatum(label: "Jan", value: 40),
        LumenChartDatum(label: "Feb", value: 65),
        LumenChartDatum(label: "Mar", value: 52)
    ]

    var body: some View {
        LumenLineChart(photos)
            .frame(height: 180)
    }
}

// LumenHistogram
// For: Seeing how raw measurements, such as song lengths, spread when you haven't counted them.
// Instead: `LumenBarChart` when you already have a count for each group.
// Shown: Data & Git
struct LumenHistogramExample: View {
    private let minutes = [2.1, 2.8, 3.0, 3.2, 3.4, 3.5, 4.1, 4.4, 5.9]

    var body: some View {
        LumenHistogram(values: minutes, binCount: 4)
            .frame(height: 180)
    }
}

// .lumenChartStyle
// For: A chart you draw with Swift Charts that should have the theme's colors, grid and fonts.
// Instead: `LumenBarChart`, `LumenLineChart` or `LumenHistogram` when one of them fits.
struct LumenChartStyleExample: View {
    var body: some View {
        Chart {
            AreaMark(x: .value("Day", 1), y: .value("Steps", 4200))
            AreaMark(x: .value("Day", 2), y: .value("Steps", 6100))
            AreaMark(x: .value("Day", 3), y: .value("Steps", 5300))
        }
        .lumenChartStyle()
        .frame(height: 180)
    }
}
