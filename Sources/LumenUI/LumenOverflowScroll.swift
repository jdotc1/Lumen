import SwiftUI

/// App content that fills the height it's given and scrolls when it's taller, in one identity: its
/// fields, selections and tasks carry on when it crosses from one to the other. (`ViewThatFits` with
/// a plain and a scrolling copy starts the content over at that point.)
///
/// Its ideal height is the content's own, so a sheet still sizes to what it shows.
struct LumenOverflowScroll<Content: View>: View {
    /// Space after the content while it scrolls.
    var endPadding: CGFloat = 0
    @ViewBuilder var content: Content

    @State private var viewport: CGFloat?
    @State private var natural: CGFloat?
    @Environment(\.lumenRendersOffscreen) private var rendersOffscreen

    var body: some View {
        if rendersOffscreen {
            // A scroll view doesn't draw offscreen, so only content that needs one gets one. A picture
            // is taken once: there's no state to keep.
            ViewThatFits(in: .vertical) {
                content.frame(maxHeight: .infinity, alignment: .topLeading)
                ScrollView(.vertical) { content.padding(.bottom, endPadding) }
            }
        } else {
            ScrollView(.vertical) {
                LumenOverflowLayout(viewport: viewport, endPadding: endPadding) {
                    content
                    Color.clear.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { natural = $0 }
                }
            }
            .scrollBounceBehavior(.basedOnSize)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { viewport = $0 }
            // From the content alone, never from the viewport, so the ideal can shrink again.
            .frame(idealHeight: natural, maxHeight: .infinity)
        }
    }
}

/// The content at the viewport's height, or at its own when that's taller. The second subview is
/// given the content's own height, to report it.
private struct LumenOverflowLayout: Layout {
    let viewport: CGFloat?
    let endPadding: CGFloat

    private func natural(_ width: CGFloat?, _ subviews: Subviews) -> CGSize {
        let size = subviews[0].sizeThatFits(.init(width: width, height: nil))
        return CGSize(width: size.width, height: size.height.rounded(.up))
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let size = natural(proposal.width, subviews)
        let height = viewport.map { size.height <= $0 ? $0 : size.height + endPadding } ?? size.height
        return CGSize(width: proposal.width ?? size.width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let own = natural(bounds.width, subviews).height
        let height = max(own, viewport ?? 0)
        subviews[0].place(at: bounds.origin, proposal: .init(width: bounds.width, height: height))
        subviews[1].place(at: bounds.origin, proposal: .init(width: 0, height: own))
    }
}
