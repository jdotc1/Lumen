import SwiftUI
import LumenTokens
import LumenUI

/// Every job state, live: the buttons change the jobs held here.
struct CatalogJobsSection: View {
    private static let sample = [
        LumenJob(id: "index", "Index the photo library", state: .waiting),
        LumenJob(id: "export", "Export “Summer on the coast” as a slideshow with music", systemImage: "film",
                 state: .running(progress: 0.42)),
        LumenJob(id: "sync", "Sync notes", detail: "Comparing with the copy on the server",
                 state: .running()),
        LumenJob(id: "backup", "Nightly backup", detail: "1,204 files copied", state: .finished),
        LumenJob(id: "upload", "Upload the shared album",
                 state: .failed("The server didn’t answer after three tries. Check the network connection, "
                                + "then retry; what was already sent is kept.")),
        LumenJob(id: "convert", "Convert recordings", state: .cancelled),
    ]

    @State private var jobs = Self.sample

    var body: some View {
        LumenSectionHeader("Jobs")
        LumenJobList(jobs, onCancel: { set($0, to: .cancelled) }, onRetry: { set($0, to: .running()) },
                     onRemove: { id in jobs.removeAll { $0.id == id } })
            .frame(maxWidth: 460)
        Button("Restore the Jobs") { jobs = Self.sample }
    }

    private func set(_ id: String, to state: LumenJobState) {
        guard let index = jobs.firstIndex(where: { $0.id == id }) else { return }
        jobs[index].state = state
    }
}
