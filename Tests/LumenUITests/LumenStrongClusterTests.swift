import XCTest
import LumenConformance
@testable import LumenUI

final class LumenStrongClusterTests: XCTestCase {
    private func fixture(_ name: String) throws -> Data {
        try Data(contentsOf: URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appending(path: "Fixtures/StrongClusters/\(name).png"))
    }

    /// One continuous selection band redrawn as per-byte capsules changes only the gaps and corners:
    /// the whole-image and patch rules accept it, the strong-cluster rule does not.
    func testBandRedrawnAsCapsulesFailsOnStrongClusters() throws {
        let difference = LumenSnapshot.compare(try fixture("capsules"), try fixture("band"))
        XCTAssertLessThanOrEqual(difference.differingPixelFraction, 0.005, "\(difference)")
        XCTAssertLessThanOrEqual(difference.densestPatchFraction, LumenSnapshot.patchTolerance, "\(difference)")
        XCTAssertGreaterThan(difference.strongClusterCount, LumenSnapshot.strongClusterTolerance, "\(difference)")
    }

    func testTextRenderingNoiseHasNoStrongClusters() throws {
        let difference = LumenSnapshot.compare(try fixture("noise-actual"), try fixture("noise-expected"))
        XCTAssertGreaterThan(difference.differingPixelFraction, 0, "The pair really differs")
        XCTAssertLessThanOrEqual(difference.maxChannelDelta, 32, "Only weak antialiasing differences: \(difference)")
        XCTAssertLessThanOrEqual(difference.densestPatchFraction, LumenSnapshot.patchTolerance, "\(difference)")
        XCTAssertEqual(difference.strongClusterCount, 0, "\(difference)")
    }
}
