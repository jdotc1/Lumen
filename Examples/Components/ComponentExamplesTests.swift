import AppKit
import LumenTestSupport
import LumenUI
import SwiftUI
import XCTest

/// The code in the component index compiles, because it is this target. Here each example is also drawn.
@MainActor
final class ComponentExamplesTests: XCTestCase {
    /// Every public component has an entry, every name in an entry exists, and the written files are current.
    func testTheIndexIsCompleteAndCurrent() throws {
        try assertPasses("component-index.py", "--check")
    }

    /// The README, the guides, the reference pages and the comments in the code name only what exists.
    func testEveryNameInTheDocumentsExists() throws {
        try assertPasses("doc-names.py")
    }

    /// Runs one of the package's checking scripts and fails with what it printed.
    private func assertPasses(_ script: String, _ arguments: String..., line: UInt = #line) throws {
        let process = Process(), pipe = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = ["python3", try LumenTestOutput.packageRoot().appending(path: "Scripts/\(script)").path] + arguments
        process.standardOutput = pipe
        process.standardError = pipe
        try process.run()
        let output = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        XCTAssertEqual(process.terminationStatus, 0, output, line: line)
    }

    func testExamplesDrawPart1() throws { try drawExamples(part: 0) }
    func testExamplesDrawPart2() throws { try drawExamples(part: 1) }
    func testExamplesDrawPart3() throws { try drawExamples(part: 2) }
    func testExamplesDrawPart4() throws { try drawExamples(part: 3) }

    /// Examples that show nothing by themselves.
    private static let drawNothing: Set<String> = []

    private func drawExamples(part: Int) throws {
        for (index, example) in componentExamples.enumerated() where index % 4 == part {
            let differences = try drawnPixels(of: example.view)
            XCTAssertEqual(differences == 0, Self.drawNothing.contains(example.name), "\(example.name) draws \(differences) pixels")
        }
    }

    /// How many pixels differ from the empty window's color.
    private func drawnPixels(of view: AnyView) throws -> Int {
        let window = LumenHeadlessHost.window(contentRect: CGRect(x: 0, y: 0, width: 560, height: 420), styleMask: .borderless,
                                              backing: .buffered, defer: false)
        defer { window.close() }
        window.contentView = NSHostingView(rootView: view.frame(maxWidth: .infinity, maxHeight: .infinity).lumenPaletteRoot())
        window.contentView?.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.02))
        let picture = try XCTUnwrap(NSBitmapImageRep(data: LumenHeadlessHost.png(of: window)))
        let bytes = try XCTUnwrap(picture.bitmapData), step = picture.samplesPerPixel
        var count = 0
        for y in stride(from: 0, to: picture.pixelsHigh, by: 2) {
            let row = bytes + y * picture.bytesPerRow
            for x in stride(from: 0, to: picture.pixelsWide, by: 2) where (0..<3).contains(where: {
                abs(Int(row[x * step + $0]) - Int(bytes[$0])) > 8
            }) { count += 1 }
        }
        return count
    }
}
