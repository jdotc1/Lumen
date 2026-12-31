import XCTest

/// Components take spacing and the disabled fade from the window's metrics, so a theme reaches them.
final class LumenSharedValueTests: XCTestCase {
    private func source(_ name: String) throws -> String {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "Sources/LumenUI/\(name)")
        return try String(contentsOf: url, encoding: .utf8)
    }

    func testSplitLayoutAndSettingsReadTheWindowsSpacing() throws {
        for name in ["LumenSplitLayout.swift", "LumenSettings.swift"] {
            let text = try source(name)
            XCTAssertFalse(text.contains("Lumen.Space."), name)
            XCTAssertFalse(text.contains("LumenMetrics.standard.spacing"), name)
        }
    }

    func testSelectableTextFadesByTheLayoutsDisabledOpacity() throws {
        XCTAssertTrue(try source("LumenSelectableText.swift")
            .contains(".lumenDisabledOpacity(isEnabled, target: metrics.layout.disabledOpacity"))
    }
}
