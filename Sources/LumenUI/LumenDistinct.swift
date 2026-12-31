import SwiftUI

/// A value whose `id` is its visible title unless the app gives it one of its own, so two of them can
/// have one id. SwiftUI leaves open what it draws for two elements with one id, so a `ForEach` over
/// these takes `distinct:`.
protocol LumenTitleIdentified: Identifiable where ID == String {}

extension LumenAction: LumenTitleIdentified {}
extension LumenTaskAction: LumenTitleIdentified {}
extension LumenSidebarAction: LumenTitleIdentified {}
extension LumenLaunchItem: LumenTitleIdentified {}
extension LumenCheckboxItem: LumenTitleIdentified {}
extension LumenMasterSection: LumenTitleIdentified {}
extension LumenStat: LumenTitleIdentified {}
extension LumenStripChip: LumenTitleIdentified {}
extension LumenVariableSection: LumenTitleIdentified {}
extension LumenSourceListSection: LumenTitleIdentified {}
extension LumenShortcut: LumenTitleIdentified {}
extension LumenShortcutGroup: LumenTitleIdentified {}
extension LumenCompletion: LumenTitleIdentified {}
extension LumenPaletteScope: LumenTitleIdentified {}

/// An element with an identity that no other element of its list has.
struct LumenDistinctElement<Element: Identifiable>: Identifiable {
    struct ID: Hashable {
        let id: Element.ID
        /// 0 for the first element with this id, 1 for the next.
        let occurrence: Int
    }

    let id: ID
    let element: Element
}

extension Sequence where Element: Identifiable {
    /// The elements, each told apart by its id and by which one with that id it is. An element keeps
    /// its identity when another with the same id follows it.
    var lumenDistinct: [LumenDistinctElement<Element>] {
        var seen: [Element.ID: Int] = [:]
        return map { element in
            let occurrence = seen[element.id, default: 0]
            seen[element.id] = occurrence + 1
            return LumenDistinctElement(id: .init(id: element.id, occurrence: occurrence), element: element)
        }
    }
}

extension ForEach where Content: View {
    /// A `ForEach` that draws every element, also when two have one id.
    init<Element: Identifiable>(distinct elements: some Sequence<Element>, @ViewBuilder content: @escaping (Element) -> Content)
        where Data == [LumenDistinctElement<Element>], ID == LumenDistinctElement<Element>.ID {
        self.init(elements.lumenDistinct) { content($0.element) }
    }
}

extension ForEach where Data.Element: LumenTitleIdentified, ID == String, Content: View {
    /// Never used: it makes the strict build refuse a plain `ForEach` over these values.
    @available(*, deprecated, message: "Two of these can have one title, and so one id: use ForEach(distinct:)")
    init(_ data: Data, @ViewBuilder content: @escaping (Data.Element) -> Content) {
        self.init(data, id: \.id, content: content)
    }
}
