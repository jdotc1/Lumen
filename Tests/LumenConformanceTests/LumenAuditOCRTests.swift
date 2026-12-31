import CoreML
import CoreGraphics
import LumenTestSupport
@testable import LumenUI
import Vision
import XCTest

#if DEBUG
final class LumenAuditOCRTests: XCTestCase {
    func testRequestPerformsWithCPUDevices() throws {
        let request = try LumenAuditOCR.makeRequest()
        XCTAssertEqual(request.recognitionLevel, .accurate)
        XCTAssertFalse(request.usesLanguageCorrection)
        let stages = try request.supportedComputeStageDevices
        XCTAssertFalse(stages.isEmpty)
        for (stage, supported) in stages {
            let selected = try XCTUnwrap(request.computeDevice(for: stage))
            guard case .cpu = selected else {
                return XCTFail("OCR stage \(stage) selected a non-CPU device: \(selected)")
            }
            XCTAssertTrue(supported.contains(selected))
            print("OCR stage \(stage.rawValue): \(selected)")
        }
        let context = try XCTUnwrap(CGContext(data: nil, width: 320, height: 120,
            bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        context.setFillColor(gray: 1, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: 320, height: 120))
        let image = try XCTUnwrap(context.makeImage())
        try VNImageRequestHandler(cgImage: image).perform([request])
        XCTAssertEqual(request.results?.count, 0)
    }

    /// The model can skip a legible line in a large picture. It is read again on its own, in the same place, and
    /// without the edge of the line next to it.
    func testTextTheModelSkippedIsReadWhereItIs() throws {
        let size = CGSize(width: 1200, height: 400)
        let context = try XCTUnwrap(CGContext(data: nil, width: 1200, height: 400, bitsPerComponent: 8, bytesPerRow: 0,
                                              space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        context.setFillColor(gray: 0.1, alpha: 1)
        context.fill(CGRect(origin: .zero, size: size))
        let labels = ["Open Fixture": CGPoint(x: 500, y: 300), "Disassembly": CGPoint(x: 500, y: 266),
                      "Details": CGPoint(x: 1040, y: 40), "Ready": CGPoint(x: 60, y: 40)]
        for (label, origin) in labels {
            let text = NSAttributedString(string: label, attributes: [
                .init(kCTFontAttributeName as String): CTFontCreateWithName("Helvetica" as CFString, 26, nil),
                .init(kCTForegroundColorAttributeName as String): CGColor(gray: 0.9, alpha: 1),
            ])
            context.textPosition = origin
            CTLineDraw(CTLineCreateWithAttributedString(text), context)
        }
        let handler = VNImageRequestHandler(cgImage: try XCTUnwrap(context.makeImage()))
        let request = try LumenAuditOCR.makeRequest(), detector = try LumenAuditOCR.makeLineGeometryRequest()
        try handler.perform([request, detector])
        let regions = try XCTUnwrap(detector.results)
        let all = try XCTUnwrap(request.results).map { LumenAuditOCR.Reading(observation: $0) }
        func text(_ reading: LumenAuditOCR.Reading) -> String { reading.observation.topCandidates(1).first?.string ?? "" }
        XCTAssertEqual(Set(all.map(text)), Set(labels.keys))
        XCTAssertEqual(try LumenAuditOCR.readMissed(regions, besides: all, in: handler, size: size).count, 0, "nothing was skipped")
        for skipped in all {
            let again = try LumenAuditOCR.readMissed(regions, besides: all.filter { text($0) != text(skipped) }, in: handler, size: size)
            XCTAssertEqual(again.map(text), [text(skipped)])
            let expected = skipped.inPicture(skipped.observation.boundingBox)
            let box = try XCTUnwrap(again.first.map { $0.inPicture($0.observation.boundingBox) })
            XCTAssertEqual(box.midX * size.width, expected.midX * size.width, accuracy: 6, text(skipped))
            XCTAssertEqual(box.midY * size.height, expected.midY * size.height, accuracy: 6, text(skipped))
            XCTAssertEqual(box.width * size.width, expected.width * size.width, accuracy: 12, text(skipped))
        }
    }
}
#endif
