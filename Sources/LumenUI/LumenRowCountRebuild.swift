import SwiftUI

extension View {
    /// Has a lazy list built a second time, in the same update, when the number of its rows changes. `rebuilds` is the
    /// list's own `@State`, and its `body` reads it before it builds the rows.
    ///
    /// When rows above the visible ones go away, `LazyVStack` works out where the visible ones are now by building and
    /// measuring every row before them: seconds, for thousands of rows. It doesn't when the list is built again before
    /// the update ends, which costs the rows in sight.
    func lumenRebuilds(_ rebuilds: Binding<Int>, whenRowCountChanges count: Int) -> some View {
        onChange(of: count) { rebuilds.wrappedValue &+= 1 }
    }
}
