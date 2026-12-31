import LumenTokens
import LumenUI
import SwiftUI

// Depth and Motion
// Ask what the view should seem to do. Group content on the page: a card. Float over the window:
// elevation. Draw the eye to one mark: glow. Change or appear: animation and transition. The other
// members are finishing touches: a window tint, backlit icon tiles and raised colors in dark mode.
// See also: LumenIconTile, LumenModeSwitcher, LumenSidebarSwitcher

// .lumenCard
// For: Setting related content apart from the page in a filled box with a thin border.
// Instead: `.lumenElevation` for something that floats; `LumenSettingsCard` for rows with lines between.
// Shown: States & Rows, Debugger, Editor, Conformance
struct LumenCardExample: View {
    var body: some View {
        VStack(alignment: .leading) {
            Text("Order 1042").font(.headline)
            Text("3 items, ready to ship")
        }
        .lumenCard()
    }
}

// .lumenAnimation
// For: Animating what changes when a value changes, with the timing Lumen uses for that kind of thing.
// Instead: `LumenMotion` when an action such as scrolling must run inside an animation.
// Shown: Motion
struct LumenAnimationExample: View {
    @State private var isPlaying = false

    var body: some View {
        Button(isPlaying ? "Pause" : "Play") { isPlaying.toggle() }
            .opacity(isPlaying ? 1 : 0.6)
            .lumenAnimation(.control, value: isPlaying)
    }
}

// .lumenTransition
// For: How a panel, notice or detail enters and leaves when it is added to or removed from a view.
// Instead: `.lumenAnimation` for a view that stays and only changes; a transition needs it too.
// Shown: Motion
struct LumenTransitionExample: View {
    @State private var showsDetails = false

    var body: some View {
        VStack {
            Button("Details") { showsDetails.toggle() }
            if showsDetails {
                Text("Taken in June, 4 MB")
                    .lumenTransition(.disclosure)
            }
        }
        .lumenAnimation(.disclosure, value: showsDetails)
    }
}

// .lumenElevation
// For: A shadow under a menu or popover that you draw yourself, so it floats over the window.
// Instead: `.lumenCard` for content that is part of the page.
// Shown: States & Rows
struct LumenElevationExample: View {
    var body: some View {
        Text("2 uploads left")
            .padding()
            .background(.lumen(.panelGroup), in: RoundedRectangle(cornerRadius: 10))
            .lumenElevation(.popover)
    }
}

// .lumenRaisedGround
// For: A card or popover you draw yourself, so that progress tracks and inset fields show up in dark mode.
// Instead: `.lumenCard` when a plain card will do; it already does this.
struct LumenRaisedGroundExample: View {
    var body: some View {
        LumenProgressBar(0.6)
            .padding()
            .lumenRaisedGround()
            .background(.lumen(.panelGroup))
    }
}

// .lumenAmbientWash
// For: A faint tint of the accent color across a whole window that you build yourself.
// Shown: Binary Inspector Window
struct LumenAmbientWashExample: View {
    var body: some View {
        LibraryContent()
            .lumenAmbientWash(.rising)
    }
}

// .lumenGlow
// For: A soft colored light behind one important mark, such as a large icon or a selected node.
// Instead: `.lumenElevation` for the shadow of a floating surface.
// Shown: Welcome Window, Editor
struct LumenGlowExample: View {
    var body: some View {
        LumenIconTile("music.note", hue: .huePink, size: 64)
            .lumenGlow(.hero, color: .lumen(.huePink))
            .padding(32)
    }
}

// .lumenTileBacklight
// For: A row of icon tiles of your own that casts each tile's color softly onto the surface below.
// Instead: `LumenModeSwitcher` when the tiles switch modes; it is backlit already.
struct LumenTileBacklightExample: View {
    var body: some View {
        HStack {
            LumenIconTile("photo", hue: .hueBlue, size: 28, label: "Photos")
            LumenIconTile("film", hue: .hueViolet, size: 28, label: "Videos")
        }
        .padding(12)
        .lumenTileBacklight()
    }
}

// .lumenBacklightContainer
// For: A backlit strip of your own, so that Lumen's layout checks fail if the light spills past its edge.
struct LumenBacklightContainerExample: View {
    var body: some View {
        HStack {
            LumenIconTile("tray", hue: .hueOrange, size: 28, label: "Inbox")
            LumenIconTile("archivebox", hue: .hueTeal, size: 28, label: "Archive")
        }
        .padding(12)
        .lumenTileBacklight()
        .lumenBacklightContainer("Mailbox strip")
    }
}

// .lumenBacklightExtent
// Part of: .lumenBacklightContainer
// For: A glow shape you draw yourself, so that layout checks can see how far its light reaches.
struct LumenBacklightExtentExample: View {
    var body: some View {
        Ellipse()
            .fill(.lumen(.hueBlue).opacity(0.3))
            .frame(width: 60, height: 20)
            .lumenBacklightExtent(blur: 6)
            .blur(radius: 6)
            .frame(width: 120, height: 60)
            .lumenBacklightContainer("Player strip")
    }
}

private struct LibraryContent: View {
    var body: some View { Text("Content").frame(maxWidth: .infinity, maxHeight: .infinity) }
}
