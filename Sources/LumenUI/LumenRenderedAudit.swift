#if DEBUG
import AppKit
import LumenTokens
import QuartzCore
import ObjectiveC.runtime
import Vision

/// Pixel evidence for the current process only. All AppKit state is frozen before analysis.
@_spi(LayoutAudit)
public enum LumenRenderedAudit {
    public struct Element: Sendable {
        let identity: String
        var ancestors: Set<String>
        let frame: CGRect
        let source: String
        let control: Bool
        let clip: CGRect?
        var drawnText = false
        var wrapsByCharacter = false
        var textView = false
        var opacity: CGFloat = 1
    }
    public struct Capture: @unchecked Sendable {
        public let image: CGImage
        public let frame: CGRect
        let usable: CGRect
        let chrome: CGRect
        let exclusions: [CGRect]
        let elements: [Element]
        let clips: [CGRect]
        let drawingBounds: [CGRect]
        let margin: CGFloat?
        let scaffoldMargins: [LumenScaffoldMargin]
        let reports: Set<String>
        var barItems: [LumenBarItemReport] = []
        var ownedChromeInk: [CGRect] = []
        var protectedButtons: [CGRect] = []
        var fullBleedBackgrounds: [LumenFullBleedBackground] = []
        /// Where a star field draws. Its dots are decoration, also under a clear title bar.
        var starfields: [CGRect] = []
        var fullBleedWashes: [LumenFullBleedLinearWash] = []
        var nativeControlChrome: [CGRect] = []
        var compositeOwners: [Element] = []
        var nativeMaskPreservingInk: [CGRect] = []
        var nativeMaskPreservingSources: [InkSource] = []
        var windowChromeFindings: [LumenLayoutAudit.Violation] = []
        var fixedTextRegions: [CGRect] = []
        /// Elements that draw a string, for `rendered-label-wrap`.
        var texts: [Element] = []
        /// Glass: the window server picks the colour of text on it, so a bitmap can't show it.
        var glass: [CGRect] = []
        /// The upper or lower edge of each scroll view with more content past it: what is cut there scrolls on.
        var scrolledEdges: [CGRect] = []

        var stateKey: Int {
            var hash = Hasher()
            func rect(_ value: CGRect) {
                hash.combine(value.origin.x); hash.combine(value.origin.y)
                hash.combine(value.width); hash.combine(value.height)
            }
            rect(frame); rect(usable); rect(chrome)
            for value in exclusions + clips + scrolledEdges + drawingBounds + ownedChromeInk + protectedButtons + nativeControlChrome + nativeMaskPreservingInk { rect(value) }
            hash.combine(exclusions.count); hash.combine(clips.count); hash.combine(scrolledEdges.count); hash.combine(drawingBounds.count)
            hash.combine(ownedChromeInk.count); hash.combine(protectedButtons.count); hash.combine(nativeControlChrome.count); hash.combine(nativeMaskPreservingInk.count)
            for fill in fullBleedBackgrounds {
                rect(fill.frame); hash.combine(fill.red); hash.combine(fill.green); hash.combine(fill.blue); hash.combine(fill.cornerRadius)
            }
            for wash in fullBleedWashes {
                rect(wash.frame); hash.combine(wash.start.x); hash.combine(wash.start.y)
                hash.combine(wash.end.x); hash.combine(wash.end.y)
                hash.combine(wash.tints)
                for hole in wash.excluded { rect(hole) }
                for stop in wash.stops {
                    hash.combine(stop.location); hash.combine(stop.red); hash.combine(stop.green); hash.combine(stop.blue); hash.combine(stop.alpha)
                }
            }
            for finding in windowChromeFindings { hash.combine(finding) }
            for value in fixedTextRegions { rect(value) }
            hash.combine(fixedTextRegions.count)
            hash.combine(barItems)
            hash.combine(margin)
            for declaration in scaffoldMargins {
                rect(declaration.frame); hash.combine(declaration.margin); hash.combine(declaration.depth)
            }
            for value in reports.sorted() { hash.combine(value) }
            hash.combine(texts.count)
            for element in elements + compositeOwners + texts {
                hash.combine(element.identity); hash.combine(element.source); hash.combine(element.control)
                rect(element.frame)
                if let clip = element.clip { rect(clip) }
                hash.combine(element.drawnText); hash.combine(element.wrapsByCharacter); hash.combine(element.textView)
                hash.combine(element.opacity)
                for ancestor in element.ancestors.sorted() { hash.combine(ancestor) }
            }
            if let data = image.dataProvider?.data { hash.combine(data as Data) }
            return hash.finalize()
        }
    }
    struct InkSource: Sendable {
        let frame: CGRect
        let viewClass: String
    }
    struct DetectorRegion: Sendable {
        let frame: CGRect
        let characterBoxes: [CGRect]
        let rows: [CGRect]
    }
    public struct Line: Sendable {
        public let text: String
        public let frame: CGRect
        public let confidence: Float
        public let inkPixels: Int
        var observationFrame: CGRect? = nil
        var glyphBand: CGRect? = nil
        /// Ink searched past the detector's band; nil when it touches the search edge.
        var measuredInk: CGRect? = nil
        var ownerIdentity: String? = nil

        var inkRegion: CGRect {
            glyphBand.map { CGRect(x: frame.minX, y: $0.minY, width: frame.width, height: $0.height) } ?? frame
        }
    }
    public struct Result: @unchecked Sendable {
        public let image: CGImage
        public let frame: CGRect
        public let findings: [LumenLayoutAudit.Violation]
        public let findingRects: [CGRect]
        public let lines: [Line]
        public let visionSeconds: Double
        var detectorRegions: [DetectorRegion] = []
        /// Cases a rule could not decide, per rule. They are never findings.
        public internal(set) var unresolved: [String: Int] = [:]
        package internal(set) var newRuleSeconds: Double = 0
        package internal(set) var analyzeSeconds: Double = 0
        var fixedTextRegions: [CGRect] = []

        public func observes(_ text: String) -> Bool {
            presence(of: text) != nil
        }

        /// Complete normalized label containment, with any surrounding OCR characters retained.
        public func presence(of text: String) -> (leading: String, trailing: String)? {
            let expected = normalize(text)
            guard !expected.isEmpty else { return nil }
            let visible = lines.filter { $0.inkPixels > 3 }
            func match(_ value: String) -> (leading: String, trailing: String)? {
                let recognized = normalize(value)
                guard let range = recognized.range(of: expected) else { return nil }
                return (String(recognized[..<range.lowerBound]), String(recognized[range.upperBound...]))
            }
            for line in visible {
                if let found = match(line.text) { return found }
            }
            // Only neighboring observations on the same baseline may form a recognized line.
            let ordered = visible.sorted { $0.frame.minX < $1.frame.minX }
            for (index, first) in ordered.enumerated() {
                var previous = first
                var joined = first.text
                for next in ordered.dropFirst(index + 1) {
                    let height = min(first.frame.height, next.frame.height)
                    guard abs(first.frame.minY - next.frame.minY) <= max(1, height * 0.25) else { continue }
                    let gap = next.frame.minX - previous.frame.maxX
                    guard gap >= -1, gap <= max(3, height * 0.8) else { break }
                    joined += " " + next.text
                    if let found = match(joined) { return found }
                    previous = next
                }
            }
            return nil
        }
    }
    public enum Failure: Error { case missingFrame, missingImage }

    /// Measured capture route; no general shareable-content query or permission request is used.
    @MainActor public static func capture(in window: NSWindow) throws -> Capture {
        guard let content = window.contentView, let frameView = content.superview else { throw Failure.missingFrame }
        // With accessibility active, the first query for text nodes can lay the window out again
        // (a segmented picker widens). Ask before drawing, so pixels and frames agree.
        _ = LumenLayoutAudit.textNodes(in: window)
        frameView.layoutSubtreeIfNeeded()
        frameView.displayIfNeeded()
        CATransaction.flush()
        let bounds = frameView.bounds
        guard let bitmap = frameView.bitmapImageRepForCachingDisplay(in: bounds) else { throw Failure.missingImage }
        frameView.cacheDisplay(in: bounds, to: bitmap)
        guard let image = bitmap.cgImage else { throw Failure.missingImage }
        return snapshot(window, image: image)
    }

    @MainActor private static func snapshot(_ window: NSWindow, image: CGImage) -> Capture {
        let geometry = LumenWindowGeometry(window: window)
        var exclusions = geometry.trafficLights + geometry.toolbarItems + LumenNativeSplitDividers.frames(in: window)
            + LumenNativeControlChrome.searchButtonFrames(in: window)
        var clips: [CGRect] = [], drawing: [CGRect] = [], ownedChromeInk: [CGRect] = []
        var images: [Element] = []
        var nativeMaskPreservingInk: [CGRect] = []
        var nativeMaskPreservingSources: [InkSource] = []
        var glass: [CGRect] = [], scrolledEdges: [CGRect] = []
        let nativeFields = LumenNativeControlChrome.fields(in: window)
        var fullBleedBackgrounds: [LumenFullBleedBackground] = []
        var starfields: [CGRect] = []
        var fullBleedWashes: [LumenFullBleedLinearWash] = []
        func walk(_ view: NSView, inChrome: Bool, ancestors: Set<String> = [], controlOwner: String? = nil) {
            guard !view.isHiddenOrHasHiddenAncestor, view.alphaValue > 0 else { return }
            let rect = window.convertToScreen(view.convert(view.bounds, to: nil))
            // The frame's native title and toolbar controls are owned by AppKit. Exclude their
            // individual visible bounds, never the entire titlebar or the app's content subtree.
            if inChrome, view is NSControl || view is NSTextField { exclusions.append(rect) }
            if !inChrome, view.clipsToBounds, !(view is NSClipView), !(view is NSScrollView) {
                clips.append(rect)
            }
            if view is NSGlassEffectView { glass.append(rect) }
            if let clip = view as? NSClipView, let content = clip.documentView {
                let whole = window.convertToScreen(content.convert(content.bounds, to: nil))
                if whole.minY < rect.minY - 1 { scrolledEdges.append(CGRect(x: rect.minX, y: rect.minY - 1, width: rect.width, height: 3)) }
                if whole.maxY > rect.maxY + 1 { scrolledEdges.append(CGRect(x: rect.minX, y: rect.maxY - 2, width: rect.width, height: 3)) }
            }
            if let field = view as? LumenStarfieldReportView { starfields.append(field.reportedFrame(in: window)) }
            if let background = view as? LumenFullBleedBackgroundView,
               let declaration = background.declaration(in: window) { fullBleedBackgrounds.append(declaration) }
            if let wash = view as? LumenLinearWashView {
                fullBleedWashes.append(wash.declaration(in: window))
            }
            let identity = String(describing: ObjectIdentifier(view))
            if !inChrome, view is NSImageView {
                images.append(.init(identity: controlOwner ?? identity, ancestors: ancestors,
                                    frame: rect, source: "", control: false, clip: nil))
            }
            let module = String(reflecting: type(of: view))
            let systemView = Bundle(for: type(of: view)).bundleIdentifier?.hasPrefix("com.apple.") == true
            if !inChrome, let source = view as? any LumenOwnedInkSource {
                let ink = source.ownedInkRects.map { window.convertToScreen(view.convert($0, to: nil)) }
                ownedChromeInk += ink
                nativeMaskPreservingInk += ink
                nativeMaskPreservingSources += ink.map { .init(frame: $0, viewClass: module) }
            }
            // App-defined controls that paint are drawing sources too. Only system classes
            // qualify as native; inheriting NSControl does not grant native mask ownership.
            if !inChrome, !(view is any LumenOwnedInkSource), !systemView, view !== window.contentView,
               !module.contains("Hosting"), !view.isHidden, !rect.isEmpty, paintsOwnInk(view) {
                drawing.append(rect)
                // A container hosting native chrome is not itself a competing ink source.
                // Custom drawings over/beside the native view retain their actual ownership.
                if !nativeFields.contains(where: { $0.isDescendant(of: view) }) {
                    nativeMaskPreservingInk.append(rect)
                    nativeMaskPreservingSources.append(.init(frame: rect, viewClass: module))
                }
            }
            var descendants = ancestors
            descendants.insert(identity)
            let owner = controlOwner ?? ((view is NSControl && !(view is NSImageView)) ? identity : nil)
            for child in view.subviews {
                walk(child, inChrome: inChrome && child !== window.contentView, ancestors: descendants, controlOwner: owner)
            }
        }
        if let root = window.contentView?.superview { walk(root, inChrome: true) }
        let report = LumenWindowAuditReports.record(for: window)
        let ownership = LumenAuditCompositeOwners.collect(in: window,
            elements: LumenLayoutAudit.renderedElements(in: window) + images)
        var capture = Capture(image: image, frame: window.frame, usable: geometry.contentBounds,
                       chrome: geometry.chromeBand, exclusions: exclusions,
                       elements: ownership.elements, clips: clips,
                       drawingBounds: drawing, margin: report.pageMargin, scaffoldMargins: report.scaffoldMargins,
                       reports: Set(report.visibleTexts.map(\.text)), barItems: report.barItems, ownedChromeInk: ownedChromeInk,
                       protectedButtons: geometry.trafficLights.map {
                           $0.insetBy(dx: -2 / max(1, window.backingScaleFactor), dy: -2 / max(1, window.backingScaleFactor))
                       }, fullBleedBackgrounds: fullBleedBackgrounds, starfields: starfields, fullBleedWashes: fullBleedWashes, nativeControlChrome: LumenNativeControlChrome.frames(in: window), compositeOwners: ownership.containers, nativeMaskPreservingInk: nativeMaskPreservingInk, nativeMaskPreservingSources: nativeMaskPreservingSources, windowChromeFindings: windowChromeFindings(in: window))
        capture.fixedTextRegions = report.fixedTextRegions
        capture.glass = glass
        capture.scrolledEdges = scrolledEdges
        capture.texts = (ownership.elements + LumenLayoutAudit.textNodes(in: window)).filter(\.drawnText)
        return capture
    }

    /// A transparent representable is geometry, not paint. Explicit owned-ink declarations
    /// take precedence; otherwise require a drawing implementation or visible layer content.
    @MainActor private static func paintsOwnInk(_ view: NSView) -> Bool {
        let draw = #selector(NSView.draw(_:))
        if class_getMethodImplementation(type(of: view), draw) != class_getMethodImplementation(NSView.self, draw) {
            return true
        }
        guard let layer = view.layer, !layer.isHidden, layer.opacity > 0 else { return false }
        return layer.contents != nil || (layer.backgroundColor?.alpha ?? 0) > 0
            || (layer.borderWidth > 0 && (layer.borderColor?.alpha ?? 0) > 0)
    }

    /// Character boxes within one detector region may describe several baselines.
    /// Keep rows separate; an undivided region is never evidence of a single line.
    static func characterRows(_ boxes: [CGRect]) -> [CGRect] {
        var rows: [CGRect] = []
        var commonBands: [CGRect] = []
        for box in boxes.sorted(by: { $0.midY > $1.midY }) where !box.isEmpty {
            if let index = rows.indices.first(where: {
                let overlap = min(commonBands[$0].maxY, box.maxY) - max(commonBands[$0].minY, box.minY)
                return overlap > min(commonBands[$0].height, box.height) / 2
            }) {
                rows[index] = rows[index].union(box)
                commonBands[index] = CGRect(x: 0, y: max(commonBands[index].minY, box.minY), width: 1,
                    height: min(commonBands[index].maxY, box.maxY) - max(commonBands[index].minY, box.minY))
            } else {
                rows.append(box)
                commonBands.append(CGRect(x: 0, y: box.minY, width: 1, height: box.height))
            }
        }
        return rows
    }

    public static func normalize(_ text: String) -> String {
        text.precomposedStringWithCompatibilityMapping.lowercased()
            .components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }.joined(separator: " ")
    }

    public static func analyze(_ capture: Capture) throws -> Result {
        try Task.checkCancellation()
        let analysisStart = Date()
        let pixels = try Pixels(capture)
        let request = try LumenAuditOCR.makeRequest()
        let lineGeometry = try LumenAuditOCR.makeLineGeometryRequest()
        let start = Date()
        let handler = VNImageRequestHandler(cgImage: capture.image)
        try handler.perform([request, lineGeometry])
        var recognized = (request.results ?? []).map { LumenAuditOCR.Reading(observation: $0) }
        if recognized.isEmpty {
            let fallback = try LumenAuditOCR.makeRequest(fast: true)
            try handler.perform([fallback])
            recognized = (fallback.results ?? []).map { LumenAuditOCR.Reading(observation: $0) }
        }
        recognized += try LumenAuditOCR.readMissed(lineGeometry.results ?? [], besides: recognized, in: handler,
                                                   size: CGSize(width: capture.image.width, height: capture.image.height))
        let seconds = Date().timeIntervalSince(start)
        try Task.checkCancellation()
        func screenRect(_ box: CGRect) -> CGRect {
            CGRect(x: capture.frame.minX + box.minX * capture.frame.width,
                   y: capture.frame.minY + box.minY * capture.frame.height,
                   width: box.width * capture.frame.width, height: box.height * capture.frame.height)
        }
        // Accurate recognition boxes are padded (sometimes across multiple baselines).
        // Detection supplies the glyph-height band of each line, independently of that padding.
        let detectorRegions = (lineGeometry.results ?? []).map { observation in
            let characters = (observation.characterBoxes ?? []).map { screenRect($0.boundingBox) }
            return DetectorRegion(frame: screenRect(observation.boundingBox), characterBoxes: characters,
                                  rows: characterRows(characters))
        }
        let detectedBands = detectorRegions.flatMap(\.rows)
        let excluded = capture.exclusions.map { $0.insetBy(dx: -2, dy: -2) }
        var lines: [Line] = []
        for reading in recognized {
            guard let candidate = reading.observation.topCandidates(1).first else { continue }
            let observationFrame = screenRect(reading.inPicture(reading.observation.boundingBox))
            let value = candidate.string
            var groups: [(String, CGRect)] = []
            for word in value.split(whereSeparator: { $0.isWhitespace }) {
                let box = (try? candidate.boundingBox(for: word.startIndex..<word.endIndex))?.boundingBox
                    ?? reading.observation.boundingBox
                let rect = screenRect(reading.inPicture(box))
                if excluded.contains(where: { $0.contains(rect) }) { continue }
                if excluded.contains(where: { $0.intersects(rect) }),
                   pixels.unexcludedInk(in: rect, exclusions: excluded) == 0 { continue }
                // Vision can merge neighboring toolbar buttons into one line. Preserve natural
                // word spacing but split runs separated by a control-sized gap.
                if let previous = groups.last,
                   rect.minX - previous.1.maxX < max(3, rect.height * 0.8),
                   abs(rect.midY - previous.1.midY) < rect.height / 2 {
                    groups[groups.count - 1] = (previous.0 + " " + word, previous.1.union(rect))
                } else { groups.append((String(word), rect)) }
            }
            for (text, rect) in groups {
                // A recognition box can grow down into a neighbor. Its upper line edge
                // anchors the baseline; never divide adjacent bands at their midpoint, which
                // would hide genuinely overprinted strings.
                // A detector can label a whole panel as one character. Such a box has
                // no line geometry: it must fit the recognized observation's glyph height.
                let detected = detectedBands.filter {
                    $0.intersects(rect) && $0.height <= observationFrame.height
                }.min {
                    abs($0.maxY - rect.maxY) < abs($1.maxY - rect.maxY)
                }

                // No per-line detector geometry: use this observation's own recognized
                // height, anchored at its upper baseline edge, never a detector-region union.
                let band = detected ?? observationFrame
                let region = CGRect(x: rect.minX, y: band.minY, width: rect.width, height: band.height)
                lines.append(Line(text: text, frame: rect, confidence: candidate.confidence,
                                  inkPixels: pixels.inkCount(in: region), observationFrame: observationFrame, glyphBand: band))
            }
        }
        var result = try evaluate(capture, pixels: pixels, lines: lines, visionSeconds: seconds)
        result.detectorRegions = detectorRegions
        result.analyzeSeconds = Date().timeIntervalSince(analysisStart)
        return result
    }

    /// Deterministic recognition input for focused geometry counterexamples. Production uses
    /// the same evaluator after the shared OCR request; no recognition policy is overridden.
    static func analyze(_ capture: Capture, recognizedLines: [Line]) throws -> Result {
        try evaluate(capture, pixels: Pixels(capture), lines: recognizedLines, visionSeconds: 0)
    }

    private static func evaluate(_ capture: Capture, pixels: Pixels, lines: [Line],
                                 visionSeconds: Double) throws -> Result {
        let measureStart = Date()
        var lines = lines
        for index in lines.indices { lines[index].measuredInk = pixels.measuredInk(lines[index].inkRegion) }
        // Each line belongs to the smallest drawn-text element around its middle.
        let owners = capture.texts.sorted { $0.frame.width * $0.frame.height < $1.frame.width * $1.frame.height }
        for index in lines.indices {
            let middle = CGPoint(x: lines[index].frame.midX, y: lines[index].frame.midY)
            lines[index].ownerIdentity = owners.first {
                $0.drawnText && $0.frame.insetBy(dx: -2, dy: -2).contains(middle)
            }?.identity
        }
        let measureSeconds = Date().timeIntervalSince(measureStart)
        let context = Context(capture: capture, pixels: pixels, lines: lines)
        var evidence: [Evidence] = []
        for rule in rules {
            try Task.checkCancellation()
            evidence += rule(context)
        }
        // The label-wrap rule runs last: it sees what the other rules already reported.
        let drawnTextStart = Date()
        var unresolved: [String: Int] = [:]
        evidence += labelWraps(context, after: evidence, unresolved: &unresolved)
        evidence += textContrast(context, unresolved: &unresolved)
        let drawnTextSeconds = Date().timeIntervalSince(drawnTextStart)
        var seen = Set<String>()
        let unique = evidence.filter { seen.insert("\($0.rule):\($0.rect):\($0.detail)").inserted }
        var result = Result(image: capture.image, frame: capture.frame,
                            findings: unique.map { .init(rule: $0.rule, view: $0.subject,
                                                         message: "\($0.detail); rect=\($0.rect)") },
                            findingRects: unique.map(\.rect), lines: lines, visionSeconds: visionSeconds)
        result.unresolved = unresolved
        result.newRuleSeconds = measureSeconds + drawnTextSeconds
        result.fixedTextRegions = capture.fixedTextRegions
        return result
    }

    /// Differential evidence is only meaningful for uniquely matched text runs. Reflow can merge
    /// or split lines, so match normalized substrings, not observation indices.
    public static func differential(_ small: Result, _ large: Result) -> [LumenLayoutAudit.Violation] {
        small.lines.compactMap { line in
            let short = normalize(line.text).replacingOccurrences(of: "…", with: "").replacingOccurrences(of: "...", with: "").trimmingCharacters(in: .whitespaces)
            guard short.count >= 4,
                  !large.lines.contains(where: { normalize($0.text) == normalize(line.text) }) else { return nil }
            let candidates = large.lines.filter {
                let long = normalize($0.text)
                let parts = normalize(line.text).replacingOccurrences(of: "…", with: "...")
                    .components(separatedBy: "...").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                let matches = long.contains(short) || (parts.count > 1 && parts.allSatisfy { long.contains($0) })
                return long.count > short.count + 2 && matches && $0.confidence >= 0.5
            }
            guard candidates.count == 1, line.confidence >= 0.5 else { return nil }
            // Vision can combine neighboring complete button labels after a resize.
            // Require an exact ordered reconstruction, including this observation;
            // an unrelated longer label or a genuinely growing suffix still fails.
            // A capsule or divider edge between two merged labels can read as a lone bar glyph.
            let candidate = normalize(candidates[0].text).split(separator: " ")
                .filter { !["l", "i", "|", "1"].contains($0) }.joined(separator: " ")
            let surviving = Set(large.lines.map { normalize($0.text) })
            let neighbors = small.lines.filter {
                $0.inkPixels > 3 && $0.confidence >= 0.5 &&
                abs($0.frame.minY - line.frame.minY) <= max(1, min($0.frame.height, line.frame.height) * 0.25)
            }.sorted { $0.frame.minX < $1.frame.minX }
            for (index, first) in neighbors.enumerated() {
                guard !surviving.contains(normalize(first.text)) else { continue }
                var text = normalize(first.text)
                var includesLine = first.frame == line.frame
                var previous = first
                for next in neighbors.dropFirst(index + 1) {
                    guard !surviving.contains(normalize(next.text)) else { break }
                    // Recognition boxes of adjacent labels can overlap by a few points.
                    let gap = next.frame.minX - previous.frame.maxX
                    let height = min(previous.frame.height, next.frame.height)
                    guard gap >= -max(1, height * 0.25), gap <= 2 * height else { break }
                    text += " " + normalize(next.text)
                    includesLine = includesLine || next.frame == line.frame
                    if includesLine && text == candidate { return nil }
                    previous = next
                }
            }
            return .init(rule: "rendered-truncation", view: line.text,
                         message: "recognized text grows to “\(candidates[0].text)” at the larger layout; rect=\(line.frame)")
        }
    }

    /// Compares glyph ink heights of one window captured before and after a live text-scale change.
    /// `ratio` is the resolved change (theme scale times app scale, after clamping). The returned
    /// result is `scaled` with only this rule's findings; lines that cannot be judged are counted
    /// in `unresolved`. Text declared with `lumenFixedTextSize()` is left out.
    public static func textScaleDifferential(_ base: Result, _ scaled: Result, ratio: CGFloat) -> Result {
        let rule = "text-scale-uniformity"
        func unique(_ result: Result) -> [String: Line] {
            Dictionary(grouping: result.lines.filter { $0.inkPixels > 3 }) { normalize($0.text) }
                .compactMapValues { $0.count == 1 ? $0.first : nil }
        }
        func pixelScale(_ result: Result) -> CGFloat { CGFloat(result.image.height) / result.frame.height }
        func declared(_ line: Line, in result: Result) -> Bool {
            // Each capture's regions are in its own window coordinates.
            result.fixedTextRegions.contains { $0.contains(CGPoint(x: line.frame.midX, y: line.frame.midY)) }
        }
        let before = unique(base), sy = pixelScale(scaled)
        var findings: [LumenLayoutAudit.Violation] = [], rects: [CGRect] = [], undecided = 0
        for (text, large) in unique(scaled).sorted(by: { $0.value.frame.minY > $1.value.frame.minY }) {
            guard let small = before[text], small.text == large.text,
                  small.confidence >= 0.5, large.confidence >= 0.5,
                  !declared(small, in: base), !declared(large, in: scaled) else { continue }
            guard abs(pixelScale(base) - sy) < 0.01, ratio > 1,
                  let smallInk = small.measuredInk, let largeInk = large.measuredInk else {
                undecided += 1
                continue
            }
            // Each height carries about a pixel of error, and glyph sizes round: 4% either way.
            let h = (smallInk.height * sy).rounded(), k = (largeInk.height * sy).rounded()
            let low = (h - 1) * ratio * 0.96 - 1, high = (h + 1) * ratio * 1.04 + 1
            guard h + 1 < low else {
                undecided += 1
                continue
            }
            guard k < low || k > high else { continue }
            findings.append(.init(rule: rule, view: large.text,
                message: "ink height \(Int(k)) px; \(Int(h)) px before at ratio \(ratio); rect=\(largeInk)"))
            rects.append(largeInk)
        }
        var result = Result(image: scaled.image, frame: scaled.frame, findings: findings, findingRects: rects,
                            lines: scaled.lines, visionSeconds: scaled.visionSeconds)
        if undecided > 0 { result.unresolved = [rule: undecided] }
        result.fixedTextRegions = scaled.fixedTextRegions
        return result
    }

    private struct Evidence {
        let rule: String
        let rect: CGRect
        let subject: String
        let detail: String
    }
    private final class Context {
        init(capture: Capture, pixels: Pixels, lines: [Line]) {
            self.capture = capture; self.pixels = pixels; self.lines = lines
        }
        private var measuredInk: [CGRect: CGRect] = [:]
        let capture: Capture
        let pixels: Pixels
        let lines: [Line]
        /// A dot no larger than a star, in a star field. Text that runs there has larger letters, which still count.
        private func isStar(_ rect: CGRect) -> Bool {
            rect.width <= LumenStarfieldState.largestStar && rect.height <= LumenStarfieldState.largestStar
                && capture.starfields.contains { $0.insetBy(dx: -1, dy: -1).contains(rect) }
        }

        func excluded(_ rect: CGRect, includingNativeControlChrome: Bool = true) -> Bool {
            if isStar(rect) { return true }
            let regions = capture.exclusions.map { $0.insetBy(dx: -2, dy: -2) }
                + (includingNativeControlChrome ? capture.nativeControlChrome : [])
            // Known Lumen drawing overrides both the native bezel mask and native accessory
            // exclusions. Text retains its separate search/cancel-glyph exclusion policy.
            if includingNativeControlChrome, capture.nativeMaskPreservingInk.contains(where: { $0.intersects(rect) }) {
                // This foreground was already classified before grouping. Re-estimating a
                // background from its bounding box could turn a solid stroke into its own
                // background and silently discard it.
                return false
            }
            if regions.contains(where: { $0.contains(rect) }) { return true }
            // Vision may combine several window buttons into one apparent punctuation line.
            // Ignore only when all foreground belongs to the actual native exclusions.
            guard regions.contains(where: { $0.intersects(rect) }) else { return false }
            if pixels.unexcludedInk(in: rect, exclusions: regions) == 0 { return true }
            // A star that passes right beside a window button is one shape with it.
            return capture.starfields.contains { $0.intersects(rect) }
                && pixels.unexcludedParts(in: rect, exclusions: regions).allSatisfy(isStar)
        }
        func inkFrame(_ line: Line) -> CGRect {
            if let cached = measuredInk[line.inkRegion] { return cached }
            let ink = pixels.inkBounds(in: line.inkRegion) ?? line.inkRegion
            measuredInk[line.inkRegion] = ink
            return ink
        }
        func compositeOwning(_ component: CGRect, control: Element? = nil) -> Element? {
            capture.compositeOwners.filter { owner in
                owner.identity.hasPrefix("lumen-composite:") && owner.frame.contains(component)
                    && capture.frame.contains(owner.frame)
                    && (owner.clip.map { $0.contains(owner.frame) } ?? true)
                    && (control.map { $0.ancestors.contains(owner.identity) } ?? true)
            }.min { $0.frame.width * $0.frame.height < $1.frame.width * $1.frame.height }
        }
        func ownsBoundaryInk(_ rect: CGRect) -> Bool {
            guard let owner = compositeOwning(rect) else { return false }
            return pixels.components(in: owner.frame.insetBy(dx: -12, dy: -12), excludingBackground: owner.frame).contains {
                owner.frame.contains($0) && $0.contains(rect)
            }
        }
        func owner(_ line: Line) -> Element? {
            let ink = inkFrame(line)
            let candidates = capture.elements.filter {
                let intersection = $0.frame.intersection(ink)
                return !intersection.isNull && pixels.inkCount(in: intersection) > 3
            }
            // Only independent leaves establish a composite run. A large ancestor's rectangle
            // touching the observation is not evidence that the text belongs to that ancestor.
            let leaves = candidates.filter { candidate in
                !candidates.contains { $0.identity != candidate.identity && $0.ancestors.contains(candidate.identity) }
            }
            let identities = Set(leaves.map(\.identity))
            // Native text fields omit decorative prefixes/symbols from semantic leaves. The
            // shared component explicitly declares their actual composite boundary instead.
            let needsComposite = identities.count > 1 || !leaves.contains {
                $0.frame.insetBy(dx: -1, dy: -1).contains(ink)
            }
            if needsComposite, let declared = capture.compositeOwners.filter({ composite in
                composite.identity.hasPrefix("lumen-composite:") && !leaves.isEmpty
                    && leaves.allSatisfy({ $0.ancestors.contains(composite.identity) })
            }).min(by: { $0.frame.width * $0.frame.height < $1.frame.width * $1.frame.height }) {
                return declared
            }
            if identities.count > 1, let first = leaves.first {
                let common = leaves.dropFirst().reduce(first.ancestors) { $0.intersection($1.ancestors) }
                if let composite = (capture.compositeOwners + capture.elements)
                    .filter({ common.contains($0.identity) })
                    .min(by: { $0.frame.width * $0.frame.height < $1.frame.width * $1.frame.height }) {
                    // Keep the nearest shared boundary even when ink escapes it. Climbing to a
                    // window-sized ancestor would conceal real overflow of the composite field.
                    return composite
                }
            }
            // One native control can expose several leaves: a segmented control's segments share
            // the control's identity. Recognition may read adjacent segments as one run; that run
            // belongs to the control, so its boundary is the union of those segments, not one of them.
            if identities.count == 1, leaves.count > 1, let first = leaves.first,
               !leaves.contains(where: { $0.frame.insetBy(dx: -1, dy: -1).contains(ink) }) {
                let ordered = leaves.sorted { $0.frame.minX < $1.frame.minX }
                return Element(identity: first.identity, ancestors: first.ancestors,
                               frame: ordered.map(\.frame).reduce(CGRect.null) { $0.union($1) },
                               source: ordered.map(\.source).joined(separator: " "),
                               control: first.control, clip: first.clip)
            }
            return capture.elements.filter {
                $0.frame.insetBy(dx: -1, dy: -1).contains(CGPoint(x: ink.midX, y: ink.midY))
            }.min { $0.frame.width * $0.frame.height < $1.frame.width * $1.frame.height }
        }
    }
    // One registry for all pixel/text rules; both observer and conformance consume its output.
    private static let rules: [@Sendable (Context) -> [Evidence]] = [windowChrome, chromeInk, boundaryInk, overlaps, escapes, textRules, barLabels]

    @MainActor static func windowChromeFindings(in window: NSWindow) -> [LumenLayoutAudit.Violation] {
        let report = LumenWindowAuditReports.record(for: window)
        guard report.lumenRooted else { return [] }
        var findings = report.framedTileSymbols.sorted().map { symbol in
            LumenLayoutAudit.Violation(rule: "icon-tile-frame", view: symbol,
                message: "Framed artwork is reduced inside this tile; prefer an unframed symbol")
        }
        let geometry = LumenWindowGeometry(window: window)
        let expanded = window.toolbarStyle == .preference || window.toolbarStyle == .expanded
        let buttonLine = geometry.trafficLights.first?.midY
        let separateItemRow = buttonLine.map { line in
            geometry.toolbarItems.contains { abs($0.midY - line) > max(8, $0.height / 2) }
        } ?? false
        if window.toolbar?.isVisible == true, expanded || separateItemRow, !report.preservesExpandedToolbar {
            findings.append(.init(rule: "window-toolbar-rows", view: "Window toolbar",
                                 message: "two-row toolbar style=\(window.toolbarStyle.rawValue); band=\(geometry.chromeBand.height)"))
        }
        if report.settingsWindow {
            if report.paintsWindowGlow || report.forcesToolbarBand {
                findings.append(.init(rule: "settings-native-background", view: "Settings toolbar",
                                     message: "glow=\(report.paintsWindowGlow); forcedBand=\(report.forcesToolbarBand); use the native toolbar background"))
            }
            if !report.settingsScaffold {
                findings.append(.init(rule: "settings-scaffold", view: "Settings root",
                                     message: "Use LumenSettingsSidebarView for native settings hierarchy, selection and navigation"))
            }
        }
        return findings
    }

    private static func windowChrome(_ c: Context) -> [Evidence] {
        c.capture.windowChromeFindings.map {
            Evidence(rule: $0.rule, rect: c.capture.chrome, subject: $0.view, detail: $0.message)
        }
    }

    private static func chromeInk(_ c: Context) -> [Evidence] {
        let owned = c.capture.ownedChromeInk.filter { rect in
            rect.intersects(c.capture.chrome) || c.capture.protectedButtons.contains { $0.intersects(rect) }
        }.map { Evidence(rule: "rendered-chrome", rect: $0, subject: "Lumen chrome ink",
                         detail: "owned ink intersects measured native chrome or window-button clearance") }
        return owned + c.pixels.components(in: c.capture.chrome).filter { component in
            !c.excluded(component) && component.width * c.pixels.sx >= 1 && component.height * c.pixels.sy >= 1
                && !isColumnDivider(component, c)
        }.map { .init(rule: "rendered-chrome", rect: $0, subject: "Rendered ink", detail: "foreground ink intersects native chrome") }
    }

    /// A vertical hairline over the title bar's whole height that goes on below it: the line between two columns
    /// of a window whose colors reach its top.
    private static func isColumnDivider(_ component: CGRect, _ c: Context) -> Bool {
        let chrome = c.capture.chrome, tolerance = 1 / c.pixels.sy
        guard component.width <= 1.01, component.height >= chrome.height - tolerance,
              !c.capture.protectedButtons.contains(where: { $0.intersects(component) }) else { return false }
        return c.pixels.verticalLine(component, goesOnFor: 8)
    }

    private static func boundaryInk(_ c: Context) -> [Evidence] {
        var results: [Evidence] = []
        let declarations = c.capture.scaffoldMargins
        let surfaceOwners = [LumenScaffoldMargin(frame: c.capture.usable, margin: 0, depth: -1)] + declarations
        let edges = [c.capture.frame] + c.capture.clips.filter {
            $0.width < c.capture.usable.width - 2 || $0.height < c.capture.usable.height - 2
        }
        var surfaces: [(LumenScaffoldMargin, [Int?])] = []
        var backgrounds: [(LumenScaffoldMargin, Int)] = []
        func accepts(_ point: CGPoint, for declaration: LumenScaffoldMargin) -> Bool {
            // The undeclared content owner must not borrow AppKit titlebar colors.
            // Chrome has its own ink rule; content edge/margin backgrounds use usable space.
            guard declaration.frame.contains(point) else { return false }
            let owner = LumenScaffoldMargin.owner(at: point, in: declarations)
            return owner.map { $0 == declaration } ?? (declaration.depth == -1)
        }
        func background(for declaration: LumenScaffoldMargin) -> Int {
            if let cached = backgrounds.first(where: { $0.0 == declaration }) { return cached.1 }
            let result = c.pixels.background(declaration.frame, accepting: { point in
                accepts(point, for: declaration)
            })
            backgrounds.append((declaration, result))
            return result
        }
        func surface(for declaration: LumenScaffoldMargin) -> [Int?] {
            if let cached = surfaces.first(where: { $0.0 == declaration }) { return cached.1 }
            let result = c.pixels.surfaceBackgrounds(in: declaration.frame, accepting: { point in
                accepts(point, for: declaration)
            })
            surfaces.append((declaration, result))
            return result
        }
        for declaration in surfaceOwners {
            let accepting: (CGPoint) -> Bool = { point in
                accepts(point, for: declaration) && !c.capture.scrolledEdges.contains { $0.contains(point) }
            }
            for edge in edges {
                let rects = c.pixels.boundaryContinuations(edge, surface: { surface(for: declaration) },
                    background: { background(for: declaration) }, accepting: accepting)
                for rect in rects where !c.excluded(rect) && !c.ownsBoundaryInk(rect) {
                    results.append(.init(rule: "rendered-edge", rect: rect, subject: "Rendered ink",
                                         detail: "foreground continues inward from the clipping boundary"))
                }
            }
        }
        for edge in c.capture.clips {
            for line in c.lines where edge.intersects(line.frame) && !c.excluded(line.frame, includingNativeControlChrome: false) {
                for rect in c.pixels.glyphCuts(at: edge, line: line.inkRegion) where !c.excluded(rect, includingNativeControlChrome: false) {
                    results.append(.init(rule: "rendered-edge", rect: rect, subject: line.text,
                                         detail: "recognized glyph ink continues through the last clipping column"))
                }
            }
        }
        let defaults = c.capture.margin.map {
            [LumenScaffoldMargin(frame: c.capture.usable, margin: $0, depth: -1)]
        } ?? []
        for declaration in defaults + declarations where declaration.margin > 0 {
            let bounds = declaration.frame, margin = declaration.margin
            let regions = [CGRect(x: bounds.minX, y: bounds.minY, width: margin, height: bounds.height),
                           CGRect(x: bounds.maxX - margin, y: bounds.minY, width: margin, height: bounds.height)]
            for region in regions {
                // Native bezel ownership never owns the field's glyphs. Check their measured
                // ink against the same margin even when a connected native fill is discounted.
                for line in c.lines where line.inkPixels > 3
                    && c.capture.nativeControlChrome.contains(where: { $0.intersects(line.frame) })
                    && !c.excluded(line.frame, includingNativeControlChrome: false) {
                    guard let ink = c.pixels.inkBounds(in: line.frame) else { continue }
                    let intrusion = ink.intersection(region).intersection(c.capture.usable)
                    guard !intrusion.isNull, intrusion.width > 2, intrusion.height > 2,
                          accepts(CGPoint(x: intrusion.midX, y: intrusion.midY), for: declaration) else { continue }
                    results.append(.init(rule: "rendered-margin", rect: intrusion, subject: line.text,
                                         detail: "recognized glyph ink enters its declaring scaffold or window page margin"))
                }
                let components = c.pixels.components(in: region.intersection(c.capture.usable),
                    background: { background(for: declaration) }, surface: { surface(for: declaration) }, accepting: { point in
                    accepts(point, for: declaration)
                })
                for component in components where !c.excluded(component) {
                    guard component.width > 2, component.height > 2 else { continue }
                    results.append(.init(rule: "rendered-margin", rect: component, subject: "Rendered ink",
                                         detail: "rendered content enters its declaring scaffold or window page margin"))
                }
            }
        }
        return results
    }

    private static func overlaps(_ c: Context) -> [Evidence] {
        var results: [Evidence] = []
        let elements = c.capture.elements
        for (index, first) in elements.enumerated() {
            for second in elements.dropFirst(index + 1) {
                guard first.identity != second.identity, !first.ancestors.contains(second.identity),
                      !second.ancestors.contains(first.identity) else { continue }
                let overlap = first.frame.intersection(second.frame)
                guard overlap.width > 2, overlap.height > 2,
                      c.pixels.inkCount(in: overlap, backgroundFrom: first.frame.union(second.frame)) > 8 else { continue }
                let rule = !first.control && !second.control && !first.source.isEmpty && !second.source.isEmpty
                    ? "rendered-text-geometry" : "rendered-overlap"
                results.append(.init(rule: rule, rect: overlap, subject: first.source,
                                     detail: "rendered ink occupies two independent semantic elements"))
            }
        }
        for control in elements where control.control {
            // A segmented control's segments share one identity; its bezel is one connected
            // component across them, owned by the control as a whole, not by any one segment.
            let owned = elements.filter { $0.identity == control.identity }.map(\.frame)
                .reduce(CGRect.null) { $0.union($1) }
            for component in c.pixels.components(in: control.frame.insetBy(dx: -12, dy: -12), excludingBackground: control.frame) {
                guard component.intersects(control.frame.insetBy(dx: 2, dy: 2)),
                      !owned.insetBy(dx: -4, dy: -4).contains(component),
                      !c.excluded(component),
                      !elements.contains(where: { $0.identity != control.identity && $0.frame.contains(component) }),
                      c.compositeOwning(component, control: control) == nil else { continue }
                results.append(.init(rule: "rendered-overlap", rect: component.intersection(control.frame),
                                     subject: control.source,
                                     detail: "unowned connected foreground crosses into a control's interior"))
            }
        }
        return results
    }

    private static func escapes(_ c: Context) -> [Evidence] {
        var results: [Evidence] = []
        for bounds in c.capture.drawingBounds {
            for component in c.pixels.components(in: bounds.insetBy(dx: -8, dy: -8)) {
                guard component.intersects(bounds), !bounds.insetBy(dx: -1, dy: -1).contains(component),
                      !c.capture.elements.contains(where: { $0.frame.contains(component) }), !c.excluded(component) else { continue }
                results.append(.init(rule: "rendered-escape", rect: component, subject: "Native drawing",
                                     detail: "connected ink crosses its native drawing view's bounds without a semantic owner"))
            }
        }
        return results
    }

    private static func barLabels(_ c: Context) -> [Evidence] {
        c.capture.barItems.compactMap { item in
            guard item.mode == .full, item.role != .freeText else { return nil }
            let lines = c.lines.filter { line in
                line.inkPixels > 3 && !c.excluded(line.frame, includingNativeControlChrome: false) &&
                item.frame.insetBy(dx: -1, dy: -1).contains(c.inkFrame(line))
            }
            guard !lines.isEmpty else { return nil }
            let ink = lines.map { c.inkFrame($0) }.reduce(CGRect.null) { $0.union($1) }
            let font = NSFont.systemFont(ofSize: item.fontSize * item.textScale)
            // Glyph ink, not the advance: side bearings alone put a short label's ink under its advance.
            let typeset = CTLineCreateWithAttributedString(NSAttributedString(string: item.label, attributes: [.font: font]))
            let expected = CTLineGetImageBounds(typeset, nil).width
            guard expected > 0, ink.width < 0.96 * expected else { return nil }
            return .init(rule: "rendered-bar-squeeze", rect: ink, subject: item.label,
                         detail: "inkWidth=\(ink.width) < 0.96 × naturalInkWidth=\(expected)")
        }
    }

    private static func textRules(_ c: Context) -> [Evidence] {
        var results: [Evidence] = []
        // Measuring glyph ink scans pixels; the pairwise overlap pass below would otherwise repeat it
        // for every pair (quadratic, and seconds per audit in Debug builds).
        var measuredInk: [Int: CGRect] = [:]
        func measuredInkFrame(_ index: Int) -> CGRect {
            if let cached = measuredInk[index] { return cached }
            let frame = c.inkFrame(c.lines[index])
            measuredInk[index] = frame
            return frame
        }
        for (index, line) in c.lines.enumerated() where !c.excluded(line.frame, includingNativeControlChrome: false) && line.inkPixels > 3 {
            let owner = c.owner(line)
            // Vision's word box includes surrounding background. Ownership is a claim about
            // rendered glyphs, measured with the same foreground classifier as every ink rule.
            let inkFrame = measuredInkFrame(index)
            let geometry = "glyphBand=\(String(describing: line.glyphBand)) owner=\(owner?.identity ?? "none") source=\(owner?.source ?? "none") ownerFrame=\(String(describing: owner?.frame)) recognizedBox=\(line.frame) inkFrame=\(inkFrame)"
            let source = owner?.source ?? c.capture.reports.first(where: { normalize($0) == normalize(line.text) })
            let ownedLines = owner.map { owner in
                c.lines.filter { c.owner($0)?.identity == owner.identity }.sorted {
                    abs($0.frame.midY - $1.frame.midY) > 2 ? $0.frame.midY > $1.frame.midY : $0.frame.minX < $1.frame.minX
                }
            } ?? [line]
            let recognized = ownedLines.map(\.text).joined(separator: " ")
            let ellipsis = recognized.contains("…") || recognized.contains("...")
            let obstructed = owner.map { element in
                c.capture.elements.contains { other in
                    other.identity != element.identity && !other.ancestors.contains(element.identity)
                        && !element.ancestors.contains(other.identity) && other.frame.intersects(line.frame)
                }
            } ?? false
            let permittedFreeText = c.capture.barItems.contains {
                $0.role == .freeText && $0.truncation == .middle && $0.frame.insetBy(dx: -1, dy: -1).contains(inkFrame)
            }
            if let source, !source.isEmpty, !obstructed, !permittedFreeText, ownedLines.first?.frame == line.frame {
                let shorter = normalize(source).count > normalize(recognized).count
                if (ellipsis && !source.contains("…") && !source.contains("...")) ||
                    (shorter && line.confidence >= 0.5 && normalize(source).contains(normalize(recognized))) {
                    results.append(.init(rule: "rendered-truncation", rect: line.frame, subject: source,
                                         detail: "recognized “\(line.text)” is shorter than its source; \(geometry)"))
                }
            }
            let crossesOwner = owner.map { !$0.frame.insetBy(dx: -1, dy: -1).contains(inkFrame) } ?? false
            if crossesOwner || !c.capture.frame.insetBy(dx: -1, dy: -1).contains(inkFrame) {
                results.append(.init(rule: "rendered-text-geometry", rect: line.frame, subject: line.text,
                                     detail: "recognized glyph ink crosses its owner or window boundary; \(geometry)"))
            }
            for (otherIndex, other) in c.lines.enumerated() where otherIndex > index && !c.excluded(other.frame, includingNativeControlChrome: false) {
                // Recognition boxes include padding between distinct baselines. Compare the
                // same measured glyph bounds used for owner containment, not that padding.
                let otherInkFrame = measuredInkFrame(otherIndex)
                let intersection = inkFrame.intersection(otherInkFrame)
                if intersection.width > 1 && intersection.height > 1 {
                    results.append(.init(rule: "rendered-text-geometry", rect: intersection, subject: line.text,
                                         detail: "recognized glyph ink overlaps; \(geometry); otherRecognizedBox=\(other.frame) otherInkFrame=\(otherInkFrame)"))
                }
            }
        }
        return results
    }

    /// Text nobody can read: even its strongest strokes stay close to what is behind them. The floor
    /// is far under a disabled or placeholder label (about 1.8:1), which stay a design's own choice.
    static let minimumTextContrast = 1.5
    private static func textContrast(_ c: Context, unresolved: inout [String: Int]) -> [Evidence] {
        let rule = "rendered-text-contrast"
        var results: [Evidence] = []
        for line in c.lines where line.confidence >= 0.3 && line.text.filter({ $0.isLetter || $0.isNumber }).count >= 3
            && !c.excluded(line.frame, includingNativeControlChrome: false) {
            guard let contrast = c.pixels.textContrast(in: line.inkRegion), contrast < minimumTextContrast else { continue }
            if c.capture.glass.contains(where: { $0.contains(CGPoint(x: line.frame.midX, y: line.frame.midY)) }) {
                unresolved[rule, default: 0] += 1
                continue
            }
            results.append(.init(rule: rule, rect: line.frame, subject: line.text,
                                 detail: "text is drawn at \(String(format: "%.2f", contrast)):1 against its background, under \(minimumTextContrast):1"))
        }
        return results
    }

    /// A line break between two letters of one ordinary word, inside one drawn string.
    private static func labelWraps(_ c: Context, after earlier: [Evidence],
                                   unresolved: inout [String: Int]) -> [Evidence] {
        let rule = "rendered-label-wrap"
        let truncated = earlier.filter { $0.rule == "rendered-truncation" }.map(\.rect)
        let lines = Dictionary(grouping: c.lines.filter {
            $0.ownerIdentity != nil && $0.confidence >= 0.5 && $0.inkPixels > 3
        }) { $0.ownerIdentity! }
        return c.capture.texts.compactMap { element -> Evidence? in
            guard element.drawnText, element.opacity > 0, !element.wrapsByCharacter, !element.textView,
                  let owned = lines[element.identity] else { return nil }
            // One entry per baseline, from the top.
            var baselines: [[Line]] = []
            for line in owned.sorted(by: { $0.frame.midY > $1.frame.midY }) {
                if let first = baselines.last?.first,
                   abs(first.frame.midY - line.frame.midY) < min(first.frame.height, line.frame.height) / 2 {
                    baselines[baselines.count - 1].append(line)
                } else { baselines.append([line]) }
            }
            guard baselines.count > 1 else { return nil }
            let rows = baselines.map { row -> (text: String, frame: CGRect, parts: [Line]) in
                let ordered = row.sorted { $0.frame.minX < $1.frame.minX }
                return (normalize(ordered.map(\.text).joined(separator: " ")),
                        ordered.map(\.frame).reduce(CGRect.null) { $0.union($1) }, ordered)
            }
            let source = WrapSource(element.source)
            if rows.contains(where: { row in
                let read = row.text.trimmingCharacters(in: CharacterSet(charactersIn: "-\u{2010}…."))
                return !source.folded.joined().contains(read)
            }) { unresolved[rule, default: 0] += 1 }
            for (upper, lower) in zip(rows, rows.dropFirst()) {
                let parts = upper.parts + lower.parts
                guard min(upper.frame.maxX, lower.frame.maxX) > max(upper.frame.minX, lower.frame.minX),
                      !upper.text.hasSuffix("-"), !upper.text.hasSuffix("\u{2010}"),
                      !parts.contains(where: { $0.text.contains("…") || $0.text.contains("...") }),
                      !parts.contains(where: { truncated.contains($0.frame) }),
                      !parts.contains(where: { line in
                          c.capture.barItems.contains { $0.mode == .full && $0.frame.insetBy(dx: -1, dy: -1).contains(c.inkFrame(line)) }
                      }),
                      source.breaksWord(upper.text, lower.text) else { continue }
                return Evidence(rule: rule, rect: upper.frame.union(lower.frame), subject: element.source,
                                detail: "a line breaks inside a word: “\(upper.text)” / “\(lower.text)”")
            }
            return nil
        }
    }

    /// A drawn string as characters, in its own case for word rules and folded for matching.
    private struct WrapSource {
        let characters: [Character]
        let folded: [String]
        init(_ source: String) {
            characters = Array(source.precomposedStringWithCompatibilityMapping
                .components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }.joined(separator: " "))
            folded = characters.map { $0.lowercased() }
        }

        /// Whether `upper` followed directly by `lower` occurs exactly once, with the join between
        /// two letters of an ordinary word of a script that separates its words.
        func breaksWord(_ upper: String, _ lower: String) -> Bool {
            let head = upper.map { String($0) }, joined = head + lower.map { String($0) }
            guard !head.isEmpty, joined.count >= 5, joined.count <= folded.count,
                  // A break at a space is an ordinary wrap, whatever else the string contains.
                  !folded.joined().contains(upper + " " + lower) else { return false }
            let starts = (0...(folded.count - joined.count)).filter { start in
                folded[start..<(start + joined.count)].elementsEqual(joined)
            }
            guard starts.count == 1 else { return false }
            let split = starts[0] + head.count
            guard split > 0, split < characters.count, characters[split - 1].isLetter, characters[split].isLetter,
                  !Self.unspaced(characters[split - 1]), !Self.unspaced(characters[split]) else { return false }
            var first = split, last = split
            while first > 0, characters[first - 1].isLetter { first -= 1 }
            while last < characters.count, characters[last].isLetter { last += 1 }
            func bounds(_ character: Character) -> Bool { character.isWhitespace || character.isPunctuation }
            guard last - first >= 4, first == 0 || bounds(characters[first - 1]),
                  last == characters.count || bounds(characters[last]) else { return false }
            var start = first, end = last
            while start > 0, characters[start - 1] != " " { start -= 1 }
            while end < characters.count, characters[end] != " " { end += 1 }
            let token = characters[start..<end]
            return !token.contains(where: \.isNumber)
                && !zip(token, token.dropFirst()).contains { $0.isLowercase && $1.isUppercase }
        }

        /// Han, kana, Thai, Lao, Khmer, Myanmar and Hangul may break between any two characters.
        static func unspaced(_ character: Character) -> Bool {
            character.unicodeScalars.contains { scalar in
                switch scalar.value {
                case 0x0E00...0x0EFF, 0x1000...0x109F, 0x1100...0x11FF, 0x1780...0x17FF, 0x3040...0x30FF,
                     0x3130...0x318F, 0x3400...0x4DBF, 0x4E00...0x9FFF, 0xAC00...0xD7AF, 0xF900...0xFAFF,
                     0xFF66...0xFF9F, 0x20000...0x3FFFF: true
                default: false
                }
            }
        }
    }

    private struct Pixels {
        let bytes: [UInt8]
        let width: Int
        let height: Int
        let frame: CGRect
        let sx: CGFloat
        let sy: CGFloat
        let fullBleedBackgrounds: [LumenFullBleedBackground]
        let fullBleedPaths: [CGPath?]
        let fullBleedWashes: [LumenFullBleedLinearWash]
        let nativeMasks: [CGRect]
        let nativeMaskPreservingInk: [CGRect]
        init(_ capture: Capture) throws {
            width = capture.image.width; height = capture.image.height; frame = capture.frame
            fullBleedBackgrounds = capture.fullBleedBackgrounds
            fullBleedPaths = capture.fullBleedBackgrounds.map { fill in
                fill.cornerRadius > 0 ? LumenTabChrome.shape(radius: fill.cornerRadius).path(in: fill.frame).cgPath : nil
            }
            fullBleedWashes = capture.fullBleedWashes
            nativeMasks = capture.nativeControlChrome
            nativeMaskPreservingInk = capture.nativeMaskPreservingInk
            sx = CGFloat(width) / frame.width; sy = CGFloat(height) / frame.height
            let width = capture.image.width, height = capture.image.height
            var storage = [UInt8](repeating: 0, count: width * height * 4)
            let success = storage.withUnsafeMutableBytes { data -> Bool in
                guard let context = CGContext(data: data.baseAddress, width: width, height: height,
                    bitsPerComponent: 8, bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
                context.draw(capture.image, in: CGRect(x: 0, y: 0, width: width, height: height))
                return true
            }
            guard success else { throw Failure.missingImage }
            bytes = storage
        }
        func region(_ rect: CGRect) -> (Int, Int, Int, Int) {
            guard rect.origin.x.isFinite, rect.origin.y.isFinite, rect.width.isFinite, rect.height.isFinite else { return (0,0,0,0) }
            let clipped = rect.intersection(frame)
            guard !clipped.isNull, !clipped.isEmpty else { return (0,0,0,0) }
            return (max(0, min(width, Int(floor((clipped.minX - frame.minX) * sx)))),
                    max(0, min(height, Int(floor((frame.maxY - clipped.maxY) * sy)))),
                    max(0, min(width, Int(ceil((clipped.maxX - frame.minX) * sx)))),
                    max(0, min(height, Int(ceil((frame.maxY - clipped.minY) * sy)))))
        }
        func color(_ x: Int, _ y: Int) -> Int {
            let i = (y * width + x) * 4
            return ((Int(bytes[i]) / 16) << 8) | ((Int(bytes[i + 1]) / 16) << 4) | (Int(bytes[i + 2]) / 16)
        }
        func background(_ rect: CGRect, excluding: CGRect? = nil,
                        accepting: (CGPoint) -> Bool = { _ in true }) -> Int {
            let (x0, y0, x1, y1) = region(rect)
            guard x1 > x0, y1 > y0 else { return 0 }
            var counts: [Int: Int] = [:]
            let excluded = excluding.map { region($0) }
            let step = max(1, Int(sqrt(Double((x1-x0) * (y1-y0)) / 4096)))
            for y in stride(from: y0, to: y1, by: step) {
                for x in stride(from: x0, to: x1, by: step) {
                    if let e = excluded, x >= e.0, x < e.2, y >= e.1, y < e.3 { continue }
                    guard accepting(point(x, y)) else { continue }
                    counts[color(x, y), default: 0] += 1
                }
            }
            // A narrow owned strip may fall between every coarse sample. Estimate
            // its actual surface instead of treating the empty histogram as black.
            if counts.isEmpty && step > 1 {
                for y in y0..<y1 { for x in x0..<x1 {
                    if let e = excluded, x >= e.0, x < e.2, y >= e.1, y < e.3 { continue }
                    guard accepting(point(x, y)) else { continue }
                    counts[color(x, y), default: 0] += 1
                } }
            }
            return counts.max { $0.value < $1.value }?.key ?? 0
        }
        func point(_ x: Int, _ y: Int) -> CGPoint {
            CGPoint(x: frame.minX + (CGFloat(x) + 0.5) / sx,
                    y: frame.maxY - (CGFloat(y) + 0.5) / sy)
        }
        func ink(_ x: Int, _ y: Int, _ background: Int, surface: [Int?]? = nil) -> Bool {
            let i = (y * width + x) * 4
            guard bytes[i + 3] > 220 else { return false }
            // A declared pigment is a local background, not an excluded rectangle.
            // Apply the same contrast test to every overlaid glyph, symbol and stroke.
            let location = point(x, y)
            var backgroundFill: LumenFullBleedBackground?
            for (index, fill) in fullBleedBackgrounds.enumerated() where fill.frame.contains(location) {
                // A current-line band paints the same continuous rounded path as its
                // shared row. Transparent corners never claim the full pigment.
                if let path = fullBleedPaths[index], !path.contains(location) { continue }
                if backgroundFill.map({ fill.frame.width * fill.frame.height < $0.frame.width * $0.frame.height }) ?? true {
                    backgroundFill = fill
                }
            }
            if let fill = backgroundFill {
                var red = Double(fill.red), green = Double(fill.green), blue = Double(fill.blue)
                // The wash adds light to the opaque destination, or tints it.
                // Only declared background paint contributes; foreground still faces the
                // unchanged contrast test against this composited local background.
                for wash in fullBleedWashes where wash.frame.contains(location) && !wash.excluded.contains(where: { $0.contains(location) }) {
                    (red, green, blue) = wash.applied(to: (red, green, blue), at: location)
                }
                return max(abs(Int(bytes[i]) - Int(red.rounded())), abs(Int(bytes[i + 1]) - Int(green.rounded())),
                           abs(Int(bytes[i + 2]) - Int(blue.rounded()))) >= 20
            }
            let local = surface?[y]
            let r = local.map { ($0 >> 16) & 255 } ?? ((background >> 8) * 16 + 8)
            let g = local.map { ($0 >> 8) & 255 } ?? (((background >> 4) & 15) * 16 + 8)
            let b = local.map { $0 & 255 } ?? ((background & 15) * 16 + 8)
            return max(abs(Int(bytes[i])-r), abs(Int(bytes[i+1])-g), abs(Int(bytes[i+2])-b)) >= 20
        }
        /// A slowly varying surface is not foreground just because it differs from a window-wide
        /// histogram mode. Estimate each row from the full owning surface, never the narrow tested
        /// margin. A robust full-height color trend prevents narrow residual ownership or
        /// a horizontal foreground stripe from defining its own local background.
        func surfaceBackgrounds(in rect: CGRect, accepting: (CGPoint) -> Bool) -> [Int?] {
            let (x0, y0, x1, y1) = region(rect)
            var rows = [Int?](repeating: nil, count: height)
            var coverage = [Double](repeating: 0, count: height)
            guard x1 > x0, y1 > y0 else { return rows }
            let step = max(1, (x1 - x0) / 128)
            for y in y0..<y1 {
                var channels = [[Int]](repeating: [], count: 3)
                func sample(_ x: Int) {
                    guard accepting(point(x, y)) else { return }
                    let i = (y * width + x) * 4
                    guard bytes[i + 3] > 220 else { return }
                    for channel in 0..<3 { channels[channel].append(Int(bytes[i + channel])) }
                }
                for x in stride(from: x0, to: x1, by: step) { sample(x) }
                var sampleWidth = step
                if channels[0].isEmpty && step > 1 {
                    sampleWidth = 1
                    for x in x0..<x1 { sample(x) }
                }
                guard !channels[0].isEmpty else { continue }
                coverage[y] = Double(channels[0].count * sampleWidth)
                let median = channels.map { $0.sorted()[$0.count / 2] }
                rows[y] = (median[0] << 16) | (median[1] << 8) | median[2]
            }
            // Use separated rows across the entire owned height, not just adjacent rows:
            // the interior of a thick foreground stripe is locally smooth too. Median
            // pairwise slopes and residuals tolerate isolated ink and mild nonlinearity.
            let occupied = (y0..<y1).filter { rows[$0] != nil }
            guard occupied.count >= 3 else { return [Int?](repeating: nil, count: height) }
            let rowStep = max(1, occupied.count / 32)
            let samples = stride(from: 0, to: occupied.count, by: rowStep).compactMap { index in
                let area = occupied[index..<min(occupied.count, index + rowStep)].reduce(0) { $0 + coverage[$1] }
                return rows[occupied[index]].map { (y: occupied[index], color: $0, area: area) }
            }
            func weightedMedian(_ values: [(value: Double, weight: Double)]) -> Double {
                let sorted = values.sorted { $0.value < $1.value }
                let midpoint = sorted.reduce(0) { $0 + $1.weight } / 2
                var accumulated = 0.0
                for sample in sorted {
                    accumulated += sample.weight
                    if accumulated >= midpoint { return sample.value }
                }
                return 0
            }
            let trends: [(Double, Double)] = [16, 8, 0].map { shift in
                func channel(_ color: Int) -> Double { Double((color >> shift) & 255) }
                var slopes: [(value: Double, weight: Double)] = []
                for (index, first) in samples.enumerated() {
                    for last in samples.dropFirst(index + 1) {
                        slopes.append(((channel(last.color) - channel(first.color)) / Double(last.y - first.y),
                                       first.area * last.area))
                    }
                }
                let slope = weightedMedian(slopes)
                // Area weighting matters when a nested owner leaves only thin strips in
                // most rows but a broad background header in the remaining rows.
                let residuals = occupied.compactMap { y in
                    rows[y].map { (value: channel($0) - slope * Double(y), weight: coverage[y]) }
                }
                return (slope, weightedMedian(residuals))
            }
            var smooth = [Int?](repeating: nil, count: height)
            for y in y0..<y1 {
                guard let color = rows[y] else { continue }
                guard [16, 8, 0].enumerated().allSatisfy({ index, shift in
                    abs(Double((color >> shift) & 255) - (trends[index].0 * Double(y) + trends[index].1)) <= 8
                }) else { continue }
                smooth[y] = color
            }
            return smooth
        }
        /// `backgroundFrom` estimates the background around a larger frame. An element that fully
        /// covers another would otherwise make the overlap its own background and read as no ink.
        func inkCount(in rect: CGRect, backgroundFrom: CGRect? = nil) -> Int {
            let (x0, y0, x1, y1) = region(rect)
            guard x1 > x0, y1 > y0 else { return 0 }
            let bg = background((backgroundFrom ?? rect).insetBy(dx: -3, dy: -3))
            var count = 0
            for y in y0..<y1 { for x in x0..<x1 where ink(x, y, bg) { count += 1 } }
            return count
        }
        /// Contrast of the strongest strokes in `rect` against its commonest colour. A fiftieth of the
        /// pixels must reach it, so a stray edge doesn't count as text; nil for an empty region, or one plain
        /// colour, where nothing is drawn.
        func textContrast(in rect: CGRect) -> Double? {
            let (x0, y0, x1, y1) = region(rect)
            guard x1 > x0, y1 > y0 else { return nil }
            var counts: [Int: Int] = [:]
            for y in y0..<y1 { for x in x0..<x1 {
                let i = (y * width + x) * 4
                counts[Int(bytes[i]) << 16 | Int(bytes[i + 1]) << 8 | Int(bytes[i + 2]), default: 0] += 1
            } }
            func color(_ value: Int) -> LumenColor {
                LumenColor(red: Double(value >> 16) / 255, green: Double(value >> 8 & 255) / 255, blue: Double(value & 255) / 255)
            }
            guard counts.count > 1,
                  let background = counts.max(by: { ($0.value, $0.key) < ($1.value, $1.key) })?.key else { return nil }
            let behind = color(background)
            var left = max(6, (x1 - x0) * (y1 - y0) / 50)
            for (contrast, count) in counts.map({ (color($0.key).contrastRatio(against: behind, in: .sRGB), $0.value) }).sorted(by: { $0.0 > $1.0 }) {
                left -= count
                if left <= 0 { return contrast }
            }
            return 1
        }
        func inkBounds(in rect: CGRect) -> CGRect? {
            let (x0, y0, x1, y1) = region(rect)
            guard x1 > x0, y1 > y0 else { return nil }
            let bg = background(rect.insetBy(dx: -3, dy: -3))
            var left = x1, top = y1, right = x0, bottom = y0
            for y in y0..<y1 { for x in x0..<x1 where ink(x, y, bg) {
                left = min(left, x); top = min(top, y)
                right = max(right, x + 1); bottom = max(bottom, y + 1)
            } }
            guard right > left, bottom > top else { return nil }
            return screenRect(left, top, right, bottom)
        }

        func unexcludedInk(in rect: CGRect, exclusions: [CGRect]) -> Int {
            let (x0,y0,x1,y1) = region(rect)
            guard x1 > x0, y1 > y0 else { return 0 }
            let bg = background(rect.insetBy(dx: -3, dy: -3))
            for y in y0..<y1 { for x in x0..<x1 where ink(x,y,bg) {
                let point = CGPoint(x: frame.minX + (CGFloat(x)+0.5)/sx,
                                    y: frame.maxY - (CGFloat(y)+0.5)/sy)
                if !exclusions.contains(where: { $0.contains(point) }) { return 1 }
            } }
            return 0
        }
        /// The connected pieces of the ink that the exclusions leave.
        func unexcludedParts(in rect: CGRect, exclusions: [CGRect]) -> [CGRect] {
            let (x0, y0, x1, y1) = region(rect)
            guard x1 > x0, y1 > y0 else { return [] }
            let bg = background(rect.insetBy(dx: -3, dy: -3))
            var left = Set<Int>(), parts: [CGRect] = []
            for y in y0..<y1 { for x in x0..<x1 where ink(x, y, bg) {
                let location = point(x, y)
                if !exclusions.contains(where: { $0.contains(location) }) { left.insert(y * width + x) }
            } }
            while let start = left.popFirst() {
                var queue = [start], minX = start % width, maxX = minX, minY = start / width, maxY = minY
                while let pixel = queue.popLast() {
                    let x = pixel % width, y = pixel / width
                    minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, y); maxY = max(maxY, y)
                    for (nextX, nextY) in [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)] where nextX >= x0 && nextX < x1 {
                        if left.remove(nextY * width + nextX) != nil { queue.append(nextY * width + nextX) }
                    }
                }
                parts.append(screenRect(minX, minY, maxX + 1, maxY + 1))
            }
            return parts
        }
        /// Ink bounds searched a quarter of the band's height above and below it; nil when there
        /// is none, or when it reaches the top or bottom of the search and may continue.
        func measuredInk(_ band: CGRect) -> CGRect? {
            let search = band.insetBy(dx: 0, dy: -band.height * 0.25)
            guard let ink = inkBounds(in: search) else { return nil }
            let (_, y0, _, y1) = region(search)
            let top = screenRect(0, y0, 1, y0 + 1).maxY, bottom = screenRect(0, y1 - 1, 1, y1).minY
            guard ink.maxY < top - 0.25 / sy, ink.minY > bottom + 0.25 / sy else { return nil }
            return ink
        }
        func screenRect(_ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int) -> CGRect {
            CGRect(x: frame.minX + CGFloat(x0) / sx, y: frame.maxY - CGFloat(y1) / sy,
                   width: CGFloat(x1-x0) / sx, height: CGFloat(y1-y0) / sy)
        }
        func components(in rect: CGRect, excludingBackground: CGRect? = nil,
                        background: (() -> Int)? = nil, surface: (() -> [Int?])? = nil,
                        accepting: (CGPoint) -> Bool = { _ in true }) -> [CGRect] {
            let (x0, y0, x1, y1) = region(rect)
            guard x1 > x0, y1 > y0 else { return [] }
            var bg = 0
            func accepted(_ x: Int, _ y: Int) -> Bool {
                let location = point(x, y)
                return accepting(location) && (!nativeMasks.contains { $0.contains(location) }
                    || nativeMaskPreservingInk.contains { $0.contains(location) })
            }
            var visited = Set<Int>(), result: [CGRect] = []
            var resolvedSurface = false
            var localSurface: [Int?]?
            for y in y0..<y1 { for x in x0..<x1 {
                let start = y * width + x
                guard !visited.contains(start), accepted(x, y) else { continue }
                if !resolvedSurface {
                    bg = background?() ?? self.background(rect, excluding: excludingBackground, accepting: { location in
                        accepting(location) && !nativeMasks.contains { $0.contains(location) }
                    })
                    localSurface = surface?()
                    resolvedSurface = true
                }
                guard ink(x, y, bg, surface: localSurface) else { continue }
                var queue = [start], cursor = 0, minX = x, maxX = x, minY = y, maxY = y
                visited.insert(start)
                while cursor < queue.count {
                    let p = queue[cursor]; cursor += 1
                    let px = p % width, py = p / width
                    minX = min(minX, px); maxX = max(maxX, px); minY = min(minY, py); maxY = max(maxY, py)
                    for (nx, ny) in [(px-1,py),(px+1,py),(px,py-1),(px,py+1)] {
                        guard nx >= x0, nx < x1, ny >= y0, ny < y1 else { continue }
                        let next = ny * width + nx
                        if !visited.contains(next), accepted(nx, ny), ink(nx,ny,bg, surface: localSurface) { visited.insert(next); queue.append(next) }
                    }
                }
                if queue.count >= 5 { result.append(screenRect(minX,minY,maxX+1,maxY+1)) }
            } }
            return result
        }
        /// Whether the line's color goes on right below it, with another one at both sides, which may differ
        /// from each other.
        func verticalLine(_ line: CGRect, goesOnFor distance: CGFloat) -> Bool {
            let (x0, y0, x1, y1) = region(line)
            let left = x0 - 2, right = x1 + 1, x = (x0 + x1) / 2, end = y1 + Int(distance * sy)
            guard x1 > x0, y1 > y0, left >= 0, right < width, end <= height else { return false }
            func same(_ x: Int, _ y: Int) -> Bool {
                let own = ((y0 + y1) / 2 * width + (x0 + x1) / 2) * 4, other = (y * width + x) * 4
                return (0..<3).allSatisfy { abs(Int(bytes[own + $0]) - Int(bytes[other + $0])) <= 4 }
            }
            return (y1..<end).allSatisfy { same(x, $0) && !same(left, $0) && !same(right, $0) }
        }
        func glyphCuts(at clip: CGRect, line: CGRect) -> [CGRect] {
            let (x0, _, x1, _) = region(clip)
            let (textX0, y0, textX1, y1) = region(line.insetBy(dx: 0, dy: -1).intersection(clip))
            guard x1 - x0 >= 3, y1 > y0 else { return [] }
            let candidates = [(x0, x0+1, abs(line.minX-clip.minX) < 2),
                              (x1-1, x1-2, abs(line.maxX-clip.maxX) < max(3, line.height))].filter {
                $0.2 && $0.0 >= textX0 && $0.0 < textX1 && $0.1 >= textX0 && $0.1 < textX1
            }
            // Most clip/line pairs are nowhere near an edge; the 4,096-sample background estimate is
            // the audit's hot spot (seconds per pass in Debug), so take it only when an edge qualifies.
            guard !candidates.isEmpty else { return [] }
            let bg = background(line.insetBy(dx: -6, dy: -6))
            var result: [CGRect] = []
            for (x, adjacent, _) in candidates {
                let ys = (y0..<y1).filter { ink(x,$0,bg) && ink(adjacent,$0,bg) }
                // A complete leading A or V can have a one-point antialiased tip on the
                // clip edge. Require a contour segment, not that isolated terminal touch.
                let minimumContinuation = max(2, Int(ceil(1.5 * sy)))
                if let first = ys.first, let last = ys.last, ys.count >= minimumContinuation {
                    result.append(screenRect(min(x,adjacent),first,max(x,adjacent)+1,last+1))
                }
            }
            return result
        }
        func boundaryContinuations(_ rect: CGRect, surface: () -> [Int?], background: () -> Int,
                                   accepting: (CGPoint) -> Bool) -> [CGRect] {
            let (x0,y0,x1,y1) = region(rect)
            guard x1-x0 > 8, y1-y0 > 8 else { return [] }
            let boundaries = [
                (((x0+4)..<(x1-4)).map { ($0,y0) }, ((x0+4)..<(x1-4)).map { ($0,y0+6) }),
                (((x0+4)..<(x1-4)).map { ($0,y1-1) }, ((x0+4)..<(x1-4)).map { ($0,y1-7) }),
                (((y0+4)..<(y1-4)).map { (x0,$0) }, ((y0+4)..<(y1-4)).map { (x0+6,$0) }),
                (((y0+4)..<(y1-4)).map { (x1-1,$0) }, ((y0+4)..<(y1-4)).map { (x1-7,$0) }),
            ].map { border, inner in
                (border.filter { accepting(point($0.0, $0.1)) },
                 inner.filter { accepting(point($0.0, $0.1)) })
            }
            // Fully covered owners have no boundary pixels and need no histogram.
            guard boundaries.contains(where: { $0.0.count >= 3 && $0.1.count >= 3 }) else { return [] }
            let bg = background()
            let localSurface = surface()
            var points: [(Int,Int)] = []
            // A clipped contour has a broad flat cut; a complete ellipse only touches its
            // frame tangentially. Compare the last row with parallel rows deeper inside.
            func boundary(_ border: [(Int, Int)], _ inner: [(Int, Int)], outward: (Int, Int)) {
                // Ink that carries on, unchanged, just past the edge was not cut by it: a clip that ends
                // inside a larger painted shape (a button's label clip inside its capsule) is no clipping.
                func continuesOutside(_ pixel: (Int, Int)) -> Bool {
                    let ox = pixel.0 + outward.0, oy = pixel.1 + outward.1
                    guard ox >= 0, ox < width, oy >= 0, oy < height else { return false }
                    let a = (pixel.1 * width + pixel.0) * 4, b = (oy * width + ox) * 4
                    guard bytes[b + 3] > 220 else { return false }
                    return max(abs(Int(bytes[a]) - Int(bytes[b])), abs(Int(bytes[a + 1]) - Int(bytes[b + 1])),
                               abs(Int(bytes[a + 2]) - Int(bytes[b + 2]))) < 12
                }
                let outerInk = border.filter { ink($0.0, $0.1, bg, surface: localSurface) && !continuesOutside($0) }
                let innerInk = inner.filter { ink($0.0, $0.1, bg, surface: localSurface) }
                func runs(_ pixels: [(Int, Int)]) -> [[(Int, Int)]] {
                    var result: [[(Int, Int)]] = []
                    for pixel in pixels {
                        if let last = result.last?.last,
                           abs(pixel.0 - last.0) + abs(pixel.1 - last.1) == 1 {
                            result[result.count - 1].append(pixel)
                        } else { result.append([pixel]) }
                    }
                    return result
                }
                let horizontal = border.first?.1 == border.last?.1
                func span(_ run: [(Int, Int)]) -> ClosedRange<Int>? {
                    guard let first = run.first, let last = run.last else { return nil }
                    return horizontal ? first.0...last.0 : first.1...last.1
                }
                // A separator along a row's edge: no thicker than a point, at least half the edge long and with
                // nothing behind it. Content cut by the edge goes on inward.
                func isSeparator(_ run: [(Int, Int)]) -> Bool {
                    guard horizontal, run.count * 2 >= border.count else { return false }
                    let depth = max(1, Int(ceil(sy)))   // The pixels in a point.
                    return run.allSatisfy { !ink($0.0, $0.1 - outward.1 * depth, bg, surface: localSurface) }
                }
                let innerRuns = runs(innerInk)
                for run in runs(outerInk) where run.count >= 3 && !isSeparator(run) {
                    guard let outerSpan = span(run) else { continue }
                    let innerCount = innerRuns.filter {
                        span($0).map { $0.overlaps(outerSpan) } ?? false
                    }.reduce(0) { $0 + $1.count }
                    // Separate thin rules touching an edge do not form one clipped contour.
                    // Count the complete matching inward run so a tangent ellipse still passes.
                    if innerCount >= 3, Double(run.count) >= Double(innerCount) * 0.75 {
                        points += run
                    }
                }
            }
            for (index, (border, inner)) in boundaries.enumerated() {
                boundary(border, inner, outward: [(0, -1), (0, 1), (-1, 0), (1, 0)][index])
            }
            guard points.count >= 3 else { return [] }
            return [screenRect(points.map(\.0).min()!,points.map(\.1).min()!,
                               points.map(\.0).max()!+1,points.map(\.1).max()!+1)]
        }
    }
}
#endif
