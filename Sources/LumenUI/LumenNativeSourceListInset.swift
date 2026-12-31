import AppKit
import SwiftUI

/// The selection geometry belongs to AppKit. Keep a non-rendering source-list row in the same
/// window so the themed rows follow that window's native style.
struct LumenNativeSourceListInsetReader: NSViewRepresentable {
    /// What macOS 27 measures. Rows use it until the window's own value arrives, and keep it if
    /// AppKit ever builds its rows in a way this can't measure.
    static let usualInset: CGFloat = 10

    let onInset: (CGFloat) -> Void

    func makeNSView(context: Context) -> MeasuringView { MeasuringView(onInset: onInset) }
    func updateNSView(_ view: MeasuringView, context: Context) { view.onInset = onInset }

    final class MeasuringView: NSView, NSOutlineViewDataSource, NSOutlineViewDelegate {
        var onInset: (CGFloat) -> Void
        private let outline = NSOutlineView()
        private let scroll = NSScrollView()
        private let item = NSObject()
        private var reportedInset: CGFloat?
        private var measuring = false
        /// Measuring makes AppKit lay this view out again a moment later, so each layout must not
        /// measure: an idle window would never come to rest. One result is enough for a window and a
        /// width; where there is none yet, a few of the next layouts try again.
        private var triesLeft = 0
        private var triedWidth: CGFloat?
        private static let tries = 5
        /// For the test of the above.
        private(set) var measurements = 0

        init(onInset: @escaping (CGFloat) -> Void) {
            self.onInset = onInset
            super.init(frame: .zero)
            isHidden = true
            outline.style = .sourceList
            outline.headerView = nil
            let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("native-selection"))
            outline.addTableColumn(column)
            outline.outlineTableColumn = column
            outline.dataSource = self
            outline.delegate = self
            scroll.documentView = outline
            addSubview(scroll)
            outline.reloadData()
            outline.selectRowIndexes(IndexSet(integer: 0), byExtendingSelection: false)
        }

        required init?(coder: NSCoder) { return nil }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            triedWidth = nil
            measure()
        }

        override func setFrameSize(_ newSize: NSSize) {
            super.setFrameSize(newSize)
            measure()
        }

        override func layout() {
            super.layout()
            measure()
        }

        private func measure() {
            guard window != nil, bounds.width > 0, !measuring else { return }
            if triedWidth != bounds.width {
                triedWidth = bounds.width
                triesLeft = Self.tries
            }
            guard triesLeft > 0 else { return }
            triesLeft -= 1
            measuring = true
            measurements += 1
            defer { measuring = false }
            scroll.frame = bounds
            outline.tableColumns.first?.width = bounds.width
            outline.frame.size = bounds.size
            scroll.layoutSubtreeIfNeeded()
            outline.layoutSubtreeIfNeeded()
            guard let row = outline.rowView(atRow: 0, makeIfNecessary: true),
                  let plate = row.subviews.compactMap({ $0 as? NSVisualEffectView })
                    .first(where: { $0.material == .selection }),
                  plate.frame.width > 0 else { return }
            let leading = plate.frame.minX - row.bounds.minX
            let trailing = row.bounds.maxX - plate.frame.maxX
            guard leading >= 0, trailing >= 0 else { return }
            triesLeft = 0
            let inset = max(leading, trailing)
            guard reportedInset != inset else { return }
            reportedInset = inset
            DispatchQueue.main.async { [weak self] in
                guard let self, self.window != nil else { return }
                self.onInset(inset)
            }
        }

        func outlineView(_ outlineView: NSOutlineView, numberOfChildrenOfItem item: Any?) -> Int { item == nil ? 1 : 0 }
        func outlineView(_ outlineView: NSOutlineView, child index: Int, ofItem item: Any?) -> Any { self.item }
        func outlineView(_ outlineView: NSOutlineView, isItemExpandable item: Any) -> Bool { false }
        func outlineView(_ outlineView: NSOutlineView, viewFor tableColumn: NSTableColumn?, item: Any) -> NSView? {
            NSView(frame: .zero)
        }
    }
}
