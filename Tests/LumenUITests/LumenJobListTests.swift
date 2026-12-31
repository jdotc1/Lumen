import AppKit
import LumenTestSupport
import SwiftUI
import XCTest
@_spi(LayoutAudit) @testable import LumenUI

@MainActor final class LumenJobListTests: LumenTextDefectCase {
    private static let states: [LumenJobState] = [
        .waiting, .running(progress: 0.4), .running(), .finished, .failed("No answer."), .cancelled,
    ]

    private func job(_ id: String, _ state: LumenJobState, detail: String? = nil) -> LumenJob {
        LumenJob(id: id, "Job \(id)", detail: detail, state: state)
    }

    private func height(_ jobs: [LumenJob], actions: Bool = true, width: CGFloat = 420) -> CGFloat {
        let ignore: ((String) -> Void)? = actions ? { _ in } : nil
        let host = NSHostingView(rootView: LumenJobList(jobs, onCancel: ignore, onRetry: ignore, onRemove: ignore)
            .frame(width: width))
        return host.fittingSize.height
    }

    // MARK: States

    func testProgressIsHeldToTheRangeAndANonFiniteValueIsUnknown() {
        XCTAssertEqual(LumenJobState.running(progress: 0.25).fraction, 0.25)
        XCTAssertEqual(LumenJobState.running(progress: -2).fraction, 0)
        XCTAssertEqual(LumenJobState.running(progress: 7).fraction, 1)
        for value in [Double.nan, .infinity, -.infinity] {
            XCTAssertNil(LumenJobState.running(progress: value).fraction, "\(value)")
        }
        XCTAssertNil(LumenJobState.running().fraction)
        XCTAssertNil(LumenJobState.finished.fraction)
    }

    func testEachStateOffersItsOwnButtons() {
        let cancel = Self.states.map(\.canCancel), retry = Self.states.map(\.canRetry), remove = Self.states.map(\.canRemove)
        XCTAssertEqual(cancel, [true, true, true, false, false, false])
        XCTAssertEqual(retry, [false, false, false, false, true, true])
        XCTAssertEqual(remove, [false, false, false, true, true, true])
    }

    func testEveryStateHasACaption() {
        XCTAssertEqual(Self.states.map { job("a", $0).caption },
                       ["Waiting", "Running", "Running", "Finished", "No answer.", "Cancelled"])
        XCTAssertEqual(Self.states.map { job("a", $0, detail: "3 files").caption },
                       ["3 files", "3 files", "3 files", "3 files", "No answer.", "3 files"],
                       "A failure's message comes before the detail")
        XCTAssertEqual(job("a", .failed("")).caption, "Failed")
        XCTAssertEqual(job("a", .running(progress: nil), detail: "").caption, "Running")
    }

    func testAJobIsAtAHundredPercentOnlyWhenAllIsDone() {
        let locale = Locale(identifier: "en_US")
        XCTAssertEqual([0, 0.29, 0.57, 0.996, 1].map { LumenJob.percent($0, locale) }, ["0%", "29%", "57%", "99%", "100%"])
    }

    func testARowKeepsItsHeightAcrossStatesAndGrowsForALongMessage() {
        for actions in [true, false] {
            let heights = Self.states.map { height([job("a", $0)], actions: actions) }
            for (state, value) in zip(Self.states, heights) {
                XCTAssertEqual(value, heights[0], accuracy: 0.5, "\(state), actions: \(actions)")
            }
        }
        let long = String(repeating: "The server did not answer. ", count: 8)
        XCTAssertGreaterThan(height([job("a", .failed(long))]), height([job("a", .failed("No answer."))]) + 20)
    }

    // MARK: Clicks

    /// Where the buttons with this label are drawn, one per row, from the top.
    private func buttons(_ label: String, in window: NSWindow) -> [CGPoint] {
        _ = LumenLayoutAudit.textNodes(in: window)
        settle(window)
        let frames = (LumenLayoutAudit.renderedElements(in: window) + LumenLayoutAudit.textNodes(in: window))
            .filter { $0.source == label }.map { window.convertFromScreen($0.frame) }
            .sorted { $0.width * $0.height < $1.width * $1.height }
        var points: [CGPoint] = []
        for frame in frames where !points.contains(where: { abs($0.y - frame.midY) < 6 }) {
            points.append(CGPoint(x: frame.midX, y: frame.midY))
        }
        return points.sorted { $0.y > $1.y }
    }

    private func click(_ point: CGPoint, in window: NSWindow) throws {
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            window.sendEvent(try XCTUnwrap(NSEvent.mouseEvent(with: type, location: point, modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
                eventNumber: 0, clickCount: 1, pressure: type == .leftMouseDown ? 1 : 0)))
        }
        settle(window)
    }

    private final class Log { var calls: [String] = [] }

    private var mixed: [LumenJob] {
        [job("one", .running(progress: 0.5)), job("two", .failed("No answer.")),
         job("three", .finished), job("four", .waiting), job("five", .cancelled)]
    }

    private func show(_ log: Log) -> NSWindow {
        host(LumenJobList(mixed, onCancel: { log.calls.append("cancel \($0)") },
                          onRetry: { log.calls.append("retry \($0)") },
                          onRemove: { log.calls.append("remove \($0)") }),
             size: CGSize(width: 420, height: 420), cell: Self.cells[0])
    }

    func testCancelRetryAndRemoveReportTheirJob() throws {
        let log = Log()
        let window = show(log)
        defer { window.close() }
        for (label, expected) in [("Cancel", ["cancel one", "cancel four"]),
                                  ("Retry", ["retry two", "retry five"]),
                                  ("Remove", ["remove two", "remove three", "remove five"])] {
            let points = buttons(label, in: window)
            XCTAssertEqual(points.count, expected.count, label)
            log.calls = []
            for point in points { try click(point, in: window) }
            XCTAssertEqual(log.calls, expected)
        }
    }

    func testAButtonsPlaceIsKeptInRowsThatDoNotOfferIt() throws {
        let window = show(Log())
        defer { window.close() }
        let first = buttons("Cancel", in: window) + buttons("Retry", in: window)
        let second = buttons("Remove", in: window)
        XCTAssertEqual(first.count, 4)
        XCTAssertEqual(second.count, 3)
        for point in first { XCTAssertEqual(point.x, first[0].x, accuracy: 0.5) }
        for point in second { XCTAssertEqual(point.x, second[0].x, accuracy: 0.5) }
    }

    func testAButtonWithoutAnActionIsNotShown() {
        let window = host(LumenJobList(mixed, onRetry: { _ in }), size: CGSize(width: 420, height: 420), cell: Self.cells[0])
        defer { window.close() }
        XCTAssertEqual(buttons("Retry", in: window).count, 2)
        XCTAssertEqual(buttons("Cancel", in: window).count, 0)
        XCTAssertEqual(buttons("Remove", in: window).count, 0)
    }

    // MARK: Narrow

    func testANarrowListDoesNotOverflow() {
        let width: CGFloat = 260
        let jobs = mixed + [LumenJob(id: "long", "A title far too long to fit on one line of a narrow pane",
                                     state: .running(progress: 1))]
        let list = LumenJobList(jobs, onCancel: { _ in }, onRetry: { _ in }, onRemove: { _ in })
        for (name, cell, density) in [("standard", Self.cells[0], LumenDensity.regular),
                                      ("text 1.3", Self.cells[1], .regular), ("compact", Self.cells[0], .compact)] {
            let window = host(list.environment(\.lumenDensity, density).frame(width: width),
                              size: CGSize(width: 420, height: 560), cell: cell)
            defer { window.close() }
            for (label, count) in [("Cancel", 3), ("Retry", 2), ("Remove", 3)] {
                let points = buttons(label, in: window)
                XCTAssertEqual(points.count, count, "\(label), \(name)")
                for point in points {
                    XCTAssertTrue((0...width).contains(point.x), "\(label) at \(point.x), \(name)")
                }
            }
        }
    }
}
