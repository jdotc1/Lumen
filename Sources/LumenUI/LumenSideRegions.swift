import SwiftUI

/// The one rule for a window's side regions (PRINCIPLES §9). The content keeps its minimum. A region without room
/// beside it makes way, the inspector first, and comes back when there is room again. What was asked for is kept
/// apart from what shows, so resizing never writes to the app.
///
/// As a modifier it goes around the regions and measures the room they have.
@MainActor
struct LumenSideRegions: ViewModifier {
    typealias Region = WritableKeyPath<LumenUtilityPanels, Bool>

    /// What a window remembers about its side regions.
    @MainActor struct Memory {
        var preferences = LumenSideRegionPreferences()
        /// Zero until the first layout.
        var availableWidth: CGFloat = 0
        let anchor = LumenWindowAnchor()
    }

    @Binding var memory: Memory
    /// The app's own choice of regions. Without one they start automatic.
    let app: Binding<LumenUtilityPanels>?
    let contentMinimum: CGFloat
    /// Nil for a region the window doesn't have.
    let sidebarMinimum: CGFloat?
    let inspectorMinimum: CGFloat?

    var requested: LumenUtilityPanels { app?.wrappedValue ?? memory.preferences.requested }
    var explicit: LumenUtilityPanels { app == nil ? memory.preferences.explicit : memory.preferences.latest ?? .init() }

    /// Until the first layout these are the ones asked for, so a window with room opens with them in place.
    var shown: LumenUtilityPanels {
        Self.visible(requested: requested, explicit: explicit,
                     width: memory.availableWidth > 0 ? memory.availableWidth : .infinity, contentMinimum: contentMinimum,
                     sidebarMinimum: sidebarMinimum, inspectorMinimum: inspectorMinimum)
    }

    /// The edges of the window where a region of its own is hidden.
    var hiddenEdges: Edge.Set {
        let shown = shown
        var edges: Edge.Set = []
        if sidebarMinimum != nil, !shown.sidebar { edges.insert(.leading) }
        if inspectorMinimum != nil, !shown.inspector { edges.insert(.trailing) }
        return edges
    }

    /// On while the region shows; nil for a region the window doesn't have. Turning it on always shows it: the
    /// other one makes way, or the window widens. Where the window can't, it beeps as an unavailable command does.
    func toggle(_ region: Region) -> Binding<Bool>? {
        guard minimum(of: region) != nil else { return nil }
        return Binding(get: { shown[keyPath: region] }, set: { value in
            memory.preferences.set(value, for: region)
            // A region that made way is still on in the app's own choice.
            if let app, app.wrappedValue[keyPath: region] != value { app.wrappedValue[keyPath: region] = value }
            guard value else { return }
            if hasRoom(for: region) { memory.anchor.widen(to: width(with: region)) } else { LumenWindowAnchor.beep() }
        })
    }

    func body(content: Content) -> some View {
        content
            // Both bounds let the regions get narrower than they need, until one of them makes way.
            .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
            .clipped()
            .background { LumenWindowAnchorReader(anchor: memory.anchor) }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { memory.availableWidth = $0 }
            .onChange(of: app?.wrappedValue) { old, new in
                guard let old, let new, let region = memory.preferences.follow(from: old, to: new),
                      minimum(of: region) != nil, hasRoom(for: region) else { return }
                // After the update that brought the change here. A toggle has widened the window by then.
                let anchor = memory.anchor, width = width(with: region)
                DispatchQueue.main.async { anchor.widen(to: width) }
            }
    }

    private func minimum(of region: Region) -> CGFloat? { region == \.sidebar ? sidebarMinimum : inspectorMinimum }

    /// The content and `region` side by side, with the divider between them.
    private func width(with region: Region) -> CGFloat { contentMinimum + (minimum(of: region) ?? 0) + 1 }

    /// Whether the window is wide enough for the content and `region`, or can be. If not, the region waits and
    /// the other one keeps its place.
    private func hasRoom(for region: Region) -> Bool {
        if memory.anchor.canBe(width(with: region)) { return true }
        memory.preferences.wait(region)
        return false
    }

    /// Worked out from intent at every width, which brings the regions back in reverse order.
    static func visible(requested: LumenUtilityPanels, explicit: LumenUtilityPanels, width: CGFloat, contentMinimum: CGFloat,
                        sidebarMinimum: CGFloat?, inspectorMinimum: CGFloat?) -> LumenUtilityPanels {
        var shown = LumenUtilityPanels(sidebar: requested.sidebar && sidebarMinimum != nil,
                                       inspector: requested.inspector && inspectorMinimum != nil)
        func requiredWidth() -> CGFloat {
            contentMinimum + (shown.sidebar ? (sidebarMinimum ?? 0) + 1 : 0)
                + (shown.inspector ? (inspectorMinimum ?? 0) + 1 : 0)
        }
        // The region asked for last yields after the other; ties retain inspector-first order.
        let sidebarFirst = explicit.inspector && !explicit.sidebar
        if requiredWidth() > width {
            if sidebarFirst { shown.sidebar = false } else { shown.inspector = false }
        }
        if requiredWidth() > width {
            if sidebarFirst { shown.inspector = false } else { shown.sidebar = false }
        }
        return shown
    }
}

extension View {
    /// For a split view whose panes at `edges` stay mounted while they're hidden. It draws its divider beside a hidden
    /// pane, too: a line along the edge of the window, with the content a point away from it. This moves that divider
    /// just past the edge, where it's clipped.
    func lumenSplitHides(_ edges: Edge.Set) -> some View { padding(edges, -1) }
}

/// What was asked for, whatever there is room for. A nil choice is automatic.
struct LumenSideRegionPreferences {
    private var sidebar: Bool?
    private var inspector: Bool?
    /// The region asked for last, on its own, while it's still wanted. It yields after the other.
    private(set) var latest: LumenUtilityPanels?

    var requested: LumenUtilityPanels { .init(sidebar: sidebar ?? true, inspector: inspector ?? true) }
    var explicit: LumenUtilityPanels { latest ?? .init(sidebar: sidebar != nil, inspector: inspector != nil) }

    mutating func set(_ value: Bool, for region: LumenSideRegions.Region) {
        if region == \.sidebar { sidebar = value } else { inspector = value }
        if value {
            latest = .init(sidebar: region == \.sidebar, inspector: region == \.inspector)
        } else if latest?[keyPath: region] == true {
            latest = nil
        }
    }

    /// No room can be made for `region`: it yields before the other one until it's asked for again.
    mutating func wait(_ region: LumenSideRegions.Region) {
        latest = .init(sidebar: region == \.inspector, inspector: region == \.sidebar)
    }

    /// The app changed its own choice. One region turned on is a request for it, as a toggle is, and is returned.
    mutating func follow(from old: LumenUtilityPanels, to new: LumenUtilityPanels) -> LumenSideRegions.Region? {
        let asked = LumenUtilityPanels(sidebar: new.sidebar && !old.sidebar, inspector: new.inspector && !old.inspector)
        if asked.sidebar != asked.inspector {
            latest = asked
            return asked.sidebar ? \.sidebar : \.inspector
        }
        if let latest, latest.sidebar && !new.sidebar || latest.inspector && !new.inspector { self.latest = nil }
        return nil
    }
}
