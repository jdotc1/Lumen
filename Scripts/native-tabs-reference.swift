import AppKit
import Foundation

// Direct AppKit bitmap rendering only. This executable must never show or activate a window.
@MainActor
final class ReferenceWindow: NSWindow {
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
    override func order(_ place: NSWindow.OrderingMode, relativeTo otherWin: Int) {
        // addTabbedWindow is permitted to reorganize its windows, never to order them onscreen.
        if place == .out { super.order(place, relativeTo: otherWin) }
    }
}

@MainActor
func inspect(_ view: NSView, indent: String = "") -> [String] {
    var lines = ["\(indent)\(type(of: view)) frame=\(NSStringFromRect(view.frame)) hidden=\(view.isHidden)"]
    if let glass = view as? NSGlassEffectView {
        lines.append("\(indent)  public glass cornerRadius=\(glass.cornerRadius) style=\(glass.style.rawValue)")
    }
    if let text = view as? NSTextField {
        lines.append("\(indent)  text=\(text.stringValue) alignment=\(text.alignment.rawValue)")
    }
    if let button = view as? NSButton {
        lines.append("\(indent)  title=\(button.title) image=\(button.image?.name() ?? "none")")
    }
    for child in view.subviews { lines += inspect(child, indent: indent + "  ") }
    return lines
}

@MainActor
func capture(_ view: NSView, rect: NSRect, to url: URL) throws {
    guard let rep = view.bitmapImageRepForCachingDisplay(in: rect) else { throw NSError(domain: "Reference", code: 1) }
    view.effectiveAppearance.performAsCurrentDrawingAppearance {
        view.cacheDisplay(in: rect, to: rep)
    }
    guard let data = rep.representation(using: .png, properties: [:]) else { throw NSError(domain: "Reference", code: 2) }
    try data.write(to: url)
}

@MainActor
func run() throws {
    let directory = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? ".build/native-tabs", isDirectory: true)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    _ = NSApplication.shared
    NSApp.setActivationPolicy(.prohibited)
    var report = ["macOS: \(ProcessInfo.processInfo.operatingSystemVersionString)",
                  "All windows: offscreen, alpha 0, never ordered in, never key/main; application activation prohibited."]
    for (name, appearance) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
        let windows = ["Document.swift", "Edited.swift", "Transcript"].map { title in
            let window = ReferenceWindow(contentRect: NSRect(x: -20000, y: -20000, width: 720, height: 180),
                                         styleMask: [.titled, .closable, .miniaturizable, .resizable],
                                         backing: .buffered, defer: false)
            window.alphaValue = 0
            window.isReleasedWhenClosed = false
            window.tabbingMode = .preferred
            window.tabbingIdentifier = "NativeReference-\(name)"
            window.title = title
            window.appearance = NSAppearance(named: appearance)
            return window
        }
        windows[1].isDocumentEdited = true
        windows[0].addTabbedWindow(windows[1], ordered: .above)
        windows[0].addTabbedWindow(windows[2], ordered: .above)
        for item in windows { item.setFrameOrigin(NSPoint(x: -20000, y: -20000)) }
        let window = windows[0]
        guard let frame = window.contentView?.superview else { throw NSError(domain: "Reference", code: 3) }
        frame.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05))
        // Joining tabs schedules a geometry restore; position the group after that work settles.
        for item in windows { item.setFrame(NSRect(x: -20000, y: -20000, width: item.frame.width, height: item.frame.height), display: false) }
        report += ["", "\(name): tab group count=\(window.tabGroup?.windows.count ?? 0), tab bar visible=\(window.tabGroup?.isTabBarVisible ?? false)",
                   "window frame=\(NSStringFromRect(window.frame)) content=\(NSStringFromRect(window.contentLayoutRect)) visible=\(window.isVisible) key=\(window.isKeyWindow) main=\(window.isMainWindow)"]
        report += inspect(frame)
        let band = NSRect(x: frame.bounds.minX, y: max(frame.bounds.minY, frame.bounds.maxY - 90), width: frame.bounds.width, height: min(90, frame.bounds.height))
        try capture(frame, rect: band, to: directory.appendingPathComponent("native-tabs-\(name)-inactive.png"))
        // A documented native segmented control is a usable tab-picker reference even if window
        // tabs defer materialization until their window is ordered onscreen.
        let picker = NSSegmentedControl(labels: ["Debug Console", "Extension Console", "Transcript"], trackingMode: .selectOne, target: nil, action: nil)
        picker.segmentStyle = .rounded
        picker.selectedSegment = 0
        picker.sizeToFit()
        let pickerWindow = ReferenceWindow(contentRect: NSRect(x: -20000, y: -20000, width: 720, height: 70), styleMask: [.borderless], backing: .buffered, defer: false)
        pickerWindow.alphaValue = 0
        pickerWindow.appearance = NSAppearance(named: appearance)
        pickerWindow.isReleasedWhenClosed = false
        picker.frame.origin = NSPoint(x: 12, y: 20)
        pickerWindow.contentView?.addSubview(picker)
        pickerWindow.contentView?.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05))
        report.append("native rounded segmented picker frame=\(NSStringFromRect(picker.frame)); fitting=\(NSStringFromSize(picker.fittingSize))")
        if let content = pickerWindow.contentView {
            try capture(content, rect: content.bounds, to: directory.appendingPathComponent("native-tabs-panel-\(name)-inactive.png"))
        }
        // No active capture: this script never makes a window key or main.
        for item in windows { item.close() }
        pickerWindow.close()
    }
    report += ["", "Active-window and real pointer-hover states are not captured: this script never makes a window key, brings it forward or activates the app."]
    try report.joined(separator: "\n").write(to: directory.appendingPathComponent("native-tabs-geometry.txt"), atomically: true, encoding: .utf8)
    print(report.joined(separator: "\n"))
}
try MainActor.assumeIsolated { try run() }
