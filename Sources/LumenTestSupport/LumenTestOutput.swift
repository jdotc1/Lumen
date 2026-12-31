import Foundation

/// Where tests write captures, reports and failure images: `.build/test-output`, which git ignores.
/// A test run must leave the checkout as it found it, so nothing goes anywhere else in or beside it.
package enum LumenTestOutput {
    private struct NoPackage: Error { let file: String }

    /// The package that holds `file`: the nearest folder above it with a `Package.swift`.
    package static func packageRoot(file: String = #filePath) throws -> URL {
        var folder = URL(fileURLWithPath: file).deletingLastPathComponent()
        while folder.path != "/" {
            if FileManager.default.fileExists(atPath: folder.appending(path: "Package.swift").path) { return folder }
            folder.deleteLastPathComponent()
        }
        throw NoPackage(file: file)
    }

    /// `.build/test-output/<name>`, created when missing.
    package static func directory(_ name: String, file: String = #filePath) throws -> URL {
        let folder = try packageRoot(file: file).appending(path: ".build/test-output/\(name)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }
}
