#if DEBUG
import CoreML
import Vision

/// Audit OCR must not depend on availability of a shared Neural Engine or GPU.
enum LumenAuditOCR {
    enum ConfigurationError: Error {
        case noComputeStages
        case cpuUnavailable(VNComputeStage)
    }

    /// The accurate model can return no observation at all for plainly legible light-on-dark text
    /// that begins with an ellipsis or is cut at a glyph edge (measured: "...ource string" at 1.3x
    /// in dark). Callers fall back to the fast model only when the accurate one found nothing.
    static func makeRequest(fast: Bool = false) throws -> VNRecognizeTextRequest {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = fast ? .fast : .accurate
        request.usesLanguageCorrection = false
        try selectCPU(for: request)
        return request
    }

    /// What was read in one area of a picture. Vision gives every box relative to the area it looked at.
    struct Reading {
        let observation: VNRecognizedTextObservation
        var area = CGRect(x: 0, y: 0, width: 1, height: 1)

        /// A box of the observation, relative to the whole picture.
        func inPicture(_ box: CGRect) -> CGRect {
            CGRect(x: area.minX + box.minX * area.width, y: area.minY + box.minY * area.height,
                   width: box.width * area.width, height: box.height * area.height)
        }
    }

    /// Reads the text that `readings` leaves out. The accurate model can skip plainly legible lines in a large
    /// picture, others with each few pixels of size (measured: 2 of 4 labels in a dark window 1600 points wide).
    /// The detector still finds them, and the model reads each one when it looks there alone.
    static func readMissed(_ regions: [VNTextObservation], besides readings: [Reading], in handler: VNImageRequestHandler,
                           size: CGSize) throws -> [Reading] {
        let read = readings.map { $0.inPicture($0.observation.boundingBox) }
        return try regions.map(\.boundingBox).filter { region in !read.contains { $0.intersects(region) } }.flatMap { region in
            // The model needs some room around the letters.
            let area = region.insetBy(dx: -region.height * size.height / size.width, dy: -region.height)
                .intersection(CGRect(x: 0, y: 0, width: 1, height: 1))
            let request = try makeRequest()
            request.regionOfInterest = area
            try handler.perform([request])
            // That room can hold the edge of the next line, which isn't what was skipped.
            return (request.results ?? []).map { Reading(observation: $0, area: area) }.filter {
                let box = $0.inPicture($0.observation.boundingBox)
                return region.contains(CGPoint(x: box.midX, y: box.midY))
            }
        }
    }

    static func makeLineGeometryRequest() throws -> VNDetectTextRectanglesRequest {
        let request = VNDetectTextRectanglesRequest()
        request.reportCharacterBoxes = true
        try selectCPU(for: request)
        return request
    }

    private static func selectCPU(for request: VNRequest) throws {
        let stages = try request.supportedComputeStageDevices
        guard !stages.isEmpty else { throw ConfigurationError.noComputeStages }
        for (stage, devices) in stages {
            guard let cpu = devices.first(where: {
                if case .cpu = $0 { return true }
                return false
            }) else { throw ConfigurationError.cpuUnavailable(stage) }
            request.setComputeDevice(cpu, for: stage)
        }
    }
}
#endif
