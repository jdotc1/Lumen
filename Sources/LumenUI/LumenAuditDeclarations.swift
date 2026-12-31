import SwiftUI

/// Regions whose text keeps one size at every text scale on purpose.
struct LumenFixedTextSizeKey: PreferenceKey {
    static let defaultValue: [CGRect] = []
    static func reduce(value: inout [CGRect], nextValue: () -> [CGRect]) {
        value.append(contentsOf: nextValue())
    }
}

/// Reports the view's frame under `key`, for the rendered audit. Draws and measures nothing.
private struct LumenFrameReport<Key: PreferenceKey>: ViewModifier where Key.Value == [CGRect] {
    func body(content: Content) -> some View {
        content.background {
            #if DEBUG
            GeometryReader { proxy in
                Color.clear.preference(key: Key.self, value: [proxy.frame(in: .global)])
            }
            .allowsHitTesting(false)   // no accessibilityHidden: see LumenTruncationWatch
            #endif
        }
    }
}

public extension View {
    /// Declares text that keeps one size at every text scale on purpose, so
    /// `textScaleDifferential` does not report it. Changes neither layout nor drawing.
    func lumenFixedTextSize() -> some View {
        modifier(LumenFrameReport<LumenFixedTextSizeKey>())
    }
}
