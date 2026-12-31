import AppKit
import SwiftUI

/// How the system draws a one-line `TextField`.
public enum LumenFieldStyle: Sendable, Hashable {
    /// Text only, for a field inside a box Lumen draws.
    case plain
    /// The system's own bordered field.
    case bordered
}

public extension View {
    /// Styles a one-line `TextField` and gives it the height of its own font. Every `TextField` in Lumen takes its
    /// style from here, right behind the field and ahead of its `.font`; `LumenFieldStyleTests` reads the sources
    /// for one that doesn't.
    ///
    /// SwiftUI makes such a field exactly one line tall. It remembers the line heights of the last three fonts
    /// by their address in memory, and a font that's gone leaves its address to the next one. So a field can
    /// get the height of a font used before: its row too tall or too short, its text off center or cut off
    /// (macOS 27.4). `SecureField` and other controls measure themselves.
    func lumenFieldStyle(_ style: LumenFieldStyle) -> some View {
        modifier(LumenFieldStyleModifier(style: style))
    }
}

/// Lays the field out at its font's height, whatever height SwiftUI gave it; the text starts at the field's top
/// either way. A field with the wrong height has it looked up again, so its text isn't cut off, nor its border the
/// wrong size. All of that happens within the layout, before anything is drawn. Where SwiftUI keeps to another
/// height than `height(of:)`, the field has SwiftUI's, as it would without this.
struct LumenFieldStyleModifier: ViewModifier {
    let style: LumenFieldStyle

    @Environment(\.font) private var font
    @Environment(\.controlSize) private var controlSize
    @Environment(\.fontResolutionContext) private var context
    /// Which of eight fonts that look the same the field has. SwiftUI looks up the height of another one.
    @State private var twin = 0
    @State private var wrongInARow = 0

    /// The fonts of one layout all have addresses of their own, so three lookups at most meet a remembered height.
    /// Past that it isn't the memory that differs but the rule, as a new macOS might have.
    static let mostInARow = 6

    func body(content: Content) -> some View {
        let height = Self.height(of: font, style: style, controlSize: controlSize, in: context)
        let sameRule = wrongInARow < Self.mostInARow
        styled(content)
            .font(twin == 0 ? font : twinFont)
            .onGeometryChange(for: Int?.self) { [twin] field in
                abs(field.size.height - height) > 0.1 ? twin : nil
            } action: { wrong in
                if wrong == nil {
                    wrongInARow = 0
                } else if wrongInARow < Self.mostInARow {
                    wrongInARow += 1
                    twin = (twin + 1) % 8
                }
            }
            // After two lookups in a row SwiftUI measures the field again only if the height on offer has changed.
            // The frame hides the difference.
            .padding(.bottom, sameRule ? CGFloat(twin) * 0.001 : 0)
            .frame(height: sameRule ? height : nil, alignment: .top)
    }

    /// A few millionths larger, which font sizes are too coarse to show.
    private var twinFont: Font {
        (font ?? Self.systemFont(for: controlSize)).scaled(by: 1 + CGFloat(twin) * 0.000_001)
    }

    @ViewBuilder private func styled(_ field: Content) -> some View {
        switch style {
        case .plain: field.textFieldStyle(.plain)
        case .bordered: field.textFieldStyle(.roundedBorder)
        }
    }

    /// The height SwiftUI means a one-line field to have: a line of its font, and the border's room around it.
    /// `context` brings in what is set for a whole view, such as a font design.
    static func height(of font: Font?, style: LumenFieldStyle, controlSize: ControlSize,
                       in context: Font.Context) -> CGFloat {
        let shown = (font ?? systemFont(for: controlSize)).resolve(in: context).ctFont as NSFont
        return measure.defaultLineHeight(for: shown) + (style == .bordered ? border : 0)
    }

    /// What a field without a font of its own has.
    private static func systemFont(for controlSize: ControlSize) -> Font {
        let size: NSControl.ControlSize = switch controlSize {
        case .mini: .mini
        case .small: .small
        default: .regular
        }
        return .system(size: NSFont.systemFontSize(for: size))
    }

    static let measure = NSLayoutManager()

    /// What the system's border adds to a line, as AppKit's own cell has it: 8 pt at every control size.
    private static let border: CGFloat = {
        let cell = NSTextFieldCell(textCell: "")
        let line = cell.cellSize.height
        cell.isBezeled = true
        cell.bezelStyle = .roundedBezel
        return cell.cellSize.height - line
    }()
}
