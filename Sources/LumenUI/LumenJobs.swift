import SwiftUI
import LumenTokens

// Work the app is doing or has done, one row a job: what it is, how far along it is, and what can
// still be done with it. The list only draws the jobs it is given; the app owns them and their state.

/// Where a job stands.
public enum LumenJobState: Hashable, Sendable {
    /// Queued and not started.
    case waiting
    /// At work. `progress` runs from 0 to 1; `nil`, or a value that isn't finite, means the amount
    /// done isn't known.
    case running(progress: Double? = nil)
    case finished
    /// Stopped by an error, with the message to show. The message wraps and is never cut.
    case failed(String)
    case cancelled
}

/// One row of a `LumenJobList`.
public struct LumenJob: Identifiable, Hashable, Sendable {
    /// Names the job to the list's actions; unique within a list.
    public let id: String
    public var title: String
    /// Shown under the title in place of the state's name; a failure shows its message instead.
    public var detail: String?
    /// The job's own symbol, shown while it runs.
    public var systemImage: String?
    public var state: LumenJobState

    public init(id: String, _ title: String, detail: String? = nil, systemImage: String? = nil,
                state: LumenJobState) {
        self.id = id
        self.title = title
        self.detail = detail
        self.systemImage = systemImage
        self.state = state
    }
}

extension LumenJobState {
    /// The known share done, held to 0…1.
    var fraction: Double? {
        guard case .running(let progress?) = self, progress.isFinite else { return nil }
        return min(max(progress, 0), 1)
    }

    var canCancel: Bool {
        switch self {
        case .waiting, .running: true
        case .finished, .failed, .cancelled: false
        }
    }

    var canRetry: Bool {
        switch self {
        case .failed, .cancelled: true
        case .waiting, .running, .finished: false
        }
    }

    var canRemove: Bool { !canCancel }
}

extension LumenJob {
    /// Whole percents, rounded down: 100% only when all is done.
    static func percent(_ fraction: Double, _ locale: Locale) -> String {
        fraction.formatted(.percent.precision(.fractionLength(0)).rounded(rule: .down).locale(locale))
    }

    /// The line under the title.
    var caption: String {
        if case .failed(let message) = state, !message.isEmpty { return message }
        if let detail, !detail.isEmpty { return detail }
        return switch state {
        case .waiting: lumenLocalized(String(localized: "Waiting", bundle: .module, comment: "Jobs state: not started yet."))
        case .running: lumenLocalized(String(localized: "Running", bundle: .module, comment: "Forms text."))
        case .finished: lumenLocalized(String(localized: "Finished", bundle: .module, comment: "Jobs state: done."))
        case .failed: lumenLocalized(String(localized: "Failed", bundle: .module, comment: "Jobs state: stopped by an error."))
        case .cancelled: lumenLocalized(String(localized: "Cancelled", bundle: .module, comment: "Jobs state: stopped by the person."))
        }
    }
}

/// Jobs in one card, in the order given: a mark for the state, the title, the progress of work under
/// way, and a line of detail or the error. Cancel, retry and remove appear where the job's state allows
/// them and the app gave the action. The card is as tall as its rows; put it in a `ScrollView` when
/// there can be many.
public struct LumenJobList: View {
    private let jobs: [LumenJob]
    private let emptyMessage: String
    private let onCancel: ((LumenJob.ID) -> Void)?
    private let onRetry: ((LumenJob.ID) -> Void)?
    private let onRemove: ((LumenJob.ID) -> Void)?

    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics
    @Environment(\.lumenRendersOffscreen) private var rendersOffscreen

    public init(_ jobs: [LumenJob], emptyMessage: String = LumenCoreDefaultStrings.noItems,
                onCancel: ((LumenJob.ID) -> Void)? = nil, onRetry: ((LumenJob.ID) -> Void)? = nil,
                onRemove: ((LumenJob.ID) -> Void)? = nil) {
        self.jobs = jobs
        self.emptyMessage = emptyMessage
        self.onCancel = onCancel
        self.onRetry = onRetry
        self.onRemove = onRemove
    }

    public var body: some View {
        LumenLazyVStack(eager: rendersOffscreen || jobs.count <= LumenLazyVStack<EmptyView>.eagerLimit,
                        alignment: .leading, spacing: 0) {
            if jobs.isEmpty {
                LumenEmptyState.inline(emptyMessage)
                    .frame(maxWidth: .infinity)
                    .padding(metrics.spacing.s5)
            }
            ForEach(distinct: jobs) { job in
                // One view for each job, so that a long list looks only at the jobs in sight.
                VStack(alignment: .leading, spacing: 0) {
                    if job.id != jobs.first?.id {
                        Rectangle().fill(palette[.borderSubtle])
                            .frame(height: metrics.stroke.hairline)
                            .padding(.horizontal, metrics.spacing.s5)
                    }
                    LumenJobRow(job: job, onCancel: onCancel, onRetry: onRetry, onRemove: onRemove)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .lumenChrome(.listBox)
    }
}

private struct LumenJobRow: View {
    let job: LumenJob
    let onCancel: ((LumenJob.ID) -> Void)?
    let onRetry: ((LumenJob.ID) -> Void)?
    let onRemove: ((LumenJob.ID) -> Void)?

    @Environment(\.lumenPalette) private var palette
    @Environment(\.lumenMetrics) private var metrics
    @Environment(\.locale) private var locale

    /// `LumenProgressBar`'s own height, which the waiting track matches.
    private let barHeight: CGFloat = 4

    var body: some View {
        HStack(spacing: metrics.spacing.s4) {
            mark
                .font(.system(size: metrics.iconSize.regular))
                .frame(width: metrics.iconSize.large)
                .accessibilityHidden(true)
            // Every row has room for a title, a bar and a caption, so a job keeps its height from
            // one state to the next; only a caption that wraps makes a row taller.
            ZStack(alignment: .leading) {
                lines(title: Text(verbatim: " "), bar: Color.clear.frame(height: barHeight),
                      caption: Text(verbatim: " "))
                    .hidden()
                    .accessibilityHidden(true)
                lines(title: title, bar: bar, caption: caption)
            }
            buttons
        }
        .padding(.leading, metrics.spacing.s5)
        // A button's glyph sits inside its hit area, which makes up the rest of the inset.
        .padding(.trailing, onCancel == nil && onRetry == nil && onRemove == nil ? metrics.spacing.s5 : metrics.spacing.s3)
        .padding(.vertical, metrics.spacing.s4)
    }

    private func lines(title: some View, bar: some View, caption: some View) -> some View {
        VStack(alignment: .leading, spacing: metrics.spacing.s2) {
            title.font(metrics.typography.body)
            bar
            caption.font(metrics.typography.caption)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private var mark: some View {
        switch job.state {
        case .waiting:
            LumenSymbol("clock").foregroundStyle(palette[.fgTertiary])
        case .running:
            LumenSymbol(job.systemImage ?? "circle.dotted").foregroundStyle(palette[.accent])
        case .finished:
            LumenSymbol("checkmark.circle.fill").foregroundStyle(palette[.statusSuccess])
        case .failed:
            LumenSymbol("xmark.octagon.fill").foregroundStyle(palette[.statusDanger])
        case .cancelled:
            LumenSymbol("slash.circle").foregroundStyle(palette[.fgTertiary])
        }
    }

    private var title: some View {
        HStack(alignment: .firstTextBaseline, spacing: metrics.spacing.s3) {
            Text(job.title)
                .lineLimit(1)
                .truncationMode(.middle)
                .foregroundStyle(palette[.fgPrimary])
                .help(job.title)
            Spacer(minLength: 0)
            if let fraction = job.state.fraction {
                // The widest figure holds the place, so the title doesn't move as the figures grow.
                ZStack(alignment: .trailing) {
                    Text(percent(1)).hidden().accessibilityHidden(true)
                    Text(percent(fraction))
                }
                .font(metrics.typography.caption.monospacedDigit())
                .foregroundStyle(palette[.fgSecondary])
                .fixedSize()
            }
        }
    }

    private func percent(_ value: Double) -> String { LumenJob.percent(value, locale) }

    @ViewBuilder private var bar: some View {
        switch job.state {
        case .waiting:
            // Nothing moves until the job starts.
            Capsule().fill(palette[.bgInset]).frame(height: barHeight).accessibilityHidden(true)
        case .running:
            LumenProgressBar(job.state.fraction, height: barHeight)
        case .finished, .failed, .cancelled:
            EmptyView()
        }
    }

    private var caption: some View {
        Text(job.caption)
            .foregroundStyle(palette[.fgSecondary])
            .lumenWrapsWithoutTruncating()
    }

    /// Two places, cancel or retry and then remove. A place is there when one of its actions was
    /// given and stays when the state offers none, so titles and bars end at one edge in every row.
    private var buttons: some View {
        HStack(spacing: 0) {
            if onCancel != nil || onRetry != nil {
                if job.state.canCancel, let onCancel {
                    LumenGlyphButton(systemImage: "xmark",
                                     title: lumenLocalized(String(localized: "Cancel", bundle: .module, comment: "Default cancel text supplied by Lumen when the app omits it."))) {
                        onCancel(job.id)
                    }
                } else if job.state.canRetry, let onRetry {
                    LumenGlyphButton(systemImage: "arrow.clockwise",
                                     title: lumenLocalized(String(localized: "Retry", bundle: .module, comment: "Jobs button: run a failed or cancelled job again."))) {
                        onRetry(job.id)
                    }
                } else {
                    emptyPlace
                }
            }
            if let onRemove {
                if job.state.canRemove {
                    LumenGlyphButton(systemImage: "minus.circle",
                                     title: lumenLocalized(String(localized: "Remove", bundle: .module, comment: "Controls text."))) {
                        onRemove(job.id)
                    }
                } else {
                    emptyPlace
                }
            }
        }
    }

    /// The size of a `LumenGlyphButton`.
    private var emptyPlace: some View {
        Color.clear.frame(width: metrics.layout.minimumHitTarget + 4, height: metrics.layout.minimumHitTarget)
    }
}
