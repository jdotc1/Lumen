import XCTest
@testable import LumenUI

@MainActor final class LumenPickersTests: XCTestCase {
    func testPermissionsRoundTrip() {
        XCTAssertEqual(LumenPermissionsGrid.octal(0o644), "0644")
        XCTAssertEqual(LumenPermissionsGrid.octal(0o7), "0007")
        XCTAssertEqual(LumenPermissionsGrid.symbolic(0o644), "rw-r--r--")
        XCTAssertEqual(LumenPermissionsGrid.symbolic(0o755), "rwxr-xr-x")
        XCTAssertEqual(LumenPermissionsGrid.mode(from: "0755"), 0o755)
        XCTAssertEqual(LumenPermissionsGrid.mode(from: "644"), 0o644)
        XCTAssertNil(LumenPermissionsGrid.mode(from: "0899"))
        XCTAssertNil(LumenPermissionsGrid.mode(from: "64"))
    }

    func testPermissionsKeepTheBitsTheyDoNotShow() {
        XCTAssertEqual(LumenPermissionsGrid.octal(0o4755), "4755")
        XCTAssertEqual(LumenPermissionsGrid.mode(from: "1777"), 0o1777)
        XCTAssertNil(LumenPermissionsGrid.mode(from: "+755"))
        let file = 0o100644   // a regular file's type, above the permissions
        XCTAssertEqual(LumenPermissionsGrid.octal(file), "0644")
        XCTAssertEqual(LumenPermissionsGrid.applying("0755", to: file), 0o100755)
        XCTAssertEqual(LumenPermissionsGrid.applying("0755", to: 0o104644), 0o100755, "Typing all four digits sets the special bits")
        XCTAssertEqual(LumenPermissionsGrid.applying(nil, to: 0o104755), 0o104755)
        XCTAssertEqual(LumenPermissionsGrid.applying("9", to: file), file)
    }

    func testSwatchStripRendersAsAnImage() {
        let image = LumenSwatchStrip.image([.red, .green, .blue])
        XCTAssertNotNil(image)
        XCTAssertEqual(image?.isTemplate, false)
    }
}
