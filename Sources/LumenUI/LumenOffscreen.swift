import SwiftUI

extension EnvironmentValues {
    /// True inside `LumenSnapshot`'s renderer, which can't draw AppKit-backed views (scroll views,
    /// drag sources, context menus). Components drop those modifiers here so golden images show them.
    @Entry package var lumenRendersOffscreen = false
    /// Set by `LumenCarousel`: item cards grow to the row's height so siblings share a bottom edge.
    @Entry var lumenMatchesRowHeight = false
}

public extension View {
    /// Draws Lumen components as they render in golden images: scroll views, text fields and menus
    /// give way to static content AppKit can draw offscreen. For an app's own snapshot harness
    /// (`ImageRenderer`); `LumenSnapshot` sets it itself.
    func lumenRendersOffscreen(_ offscreen: Bool = true) -> some View {
        environment(\.lumenRendersOffscreen, offscreen)
    }
}
