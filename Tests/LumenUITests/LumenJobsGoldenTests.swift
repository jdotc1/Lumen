import SwiftUI
import XCTest
import LumenConformance
import LumenTokens
import LumenUI

@MainActor final class LumenJobsGoldenTests: XCTestCase {
    func testJobListInEveryState() {
        let registry = LumenRegistry.core
        let directory = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appending(path: "Goldens")
        let variants = LumenSnapshot.Variant.all(for: registry.galleryThemes)
        XCTAssertEqual(variants.count, 6)
        for variant in variants {
            check(JobsSubject(), name: "jobs", variant: variant, registry: registry, directory: directory)
        }
        let standard = LumenSnapshot.Variant(themeID: LumenThemes.standardID, colorScheme: .light)
        check(JobsSubject().lumenTextScale(1.3), name: "jobs-scale-1.3",
              variant: standard, registry: registry, directory: directory)
        check(JobsSubject().environment(\.lumenDensity, .compact), name: "jobs-compact",
              variant: standard, registry: registry, directory: directory)
    }

    private func check<V: View>(_ view: V, name: String, variant: LumenSnapshot.Variant,
                               registry: LumenRegistry, directory: URL) {
        let outcome = LumenSnapshot.verify(view, named: name, size: CGSize(width: 480, height: 640),
            variant: variant, registry: registry, goldenDirectory: directory)
        if let message = outcome.failureMessage { XCTFail("\(variant.label): \(message)") }
    }
}

private struct JobsSubject: View {
    private let jobs = [
        LumenJob(id: "index", "Index the photo library", state: .waiting),
        LumenJob(id: "export", "Export “Summer on the coast” as a slideshow with music", systemImage: "film",
                 state: .running(progress: 0.42)),
        LumenJob(id: "sync", "Sync notes", detail: "Comparing with the copy on the server", state: .running()),
        LumenJob(id: "backup", "Nightly backup", detail: "1,204 files copied", state: .finished),
        LumenJob(id: "upload", "Upload the shared album",
                 state: .failed("The server didn’t answer after three tries. Check the network connection, then retry.")),
        LumenJob(id: "convert", "Convert recordings", state: .cancelled),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            LumenJobList(jobs, onCancel: { _ in }, onRetry: { _ in }, onRemove: { _ in })
            LumenJobList([], emptyMessage: "Nothing is running")
            Spacer(minLength: 0)
        }
        .padding(24)
    }
}
