import SwiftUI

/// A plain button where the app gave an action, and otherwise the same content as something to read: nothing that
/// does nothing looks as if it could be clicked.
struct LumenOptionalButton<Label: View>: View {
    let action: (() -> Void)?
    @ViewBuilder let label: Label

    var body: some View {
        if let action {
            Button(action: action) { label }.buttonStyle(.plain)
        } else {
            label.accessibilityElement(children: .combine)
        }
    }
}

extension View {
    /// Something to read only: it doesn't light up under the pointer, and a `help` around it still shows.
    func lumenReadOnly(_ isReadOnly: Bool) -> some View {
        allowsHitTesting(!isReadOnly)
            .background { if isReadOnly { Color.clear.contentShape(.rect) } }
    }

    /// A tap where there is an action for it.
    @ViewBuilder func lumenOnTap(_ action: (() -> Void)?) -> some View {
        if let action { onTapGesture(perform: action) } else { self }
    }
}
