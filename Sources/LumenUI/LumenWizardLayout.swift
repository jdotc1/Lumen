import SwiftUI

/// Geometry reported by a wizard for its structure check. Frames use SwiftUI's global
/// coordinate space; `currentPage` marks the visible page viewport, including its title.
package struct LumenWizardLayoutEntry: Equatable, Sendable {
    package enum Region: Hashable, Sendable {
        case window, stepList, currentPage, emptyState, bottomBar
        case cancelButton, backButton, continueButton
    }
    package let region: Region
    package let frame: CGRect
    package let pageCount: Int
    package let isDefaultAction: Bool

    package init(region: Region, frame: CGRect, pageCount: Int = 0, isDefaultAction: Bool = false) {
        self.region = region
        self.frame = frame
        self.pageCount = pageCount
        self.isDefaultAction = isDefaultAction
    }
}

package struct LumenWizardLayoutKey: PreferenceKey {
    package static let defaultValue: [LumenWizardLayoutEntry] = []
    package static func reduce(value: inout [LumenWizardLayoutEntry], nextValue: () -> [LumenWizardLayoutEntry]) {
        value.append(contentsOf: nextValue())
    }
}

extension View {
    func wizardRegion(_ region: LumenWizardLayoutEntry.Region,
                      pageCount: Int = 0, isDefaultAction: Bool = false) -> some View {
        background {
            GeometryReader { geometry in
                Color.clear.preference(key: LumenWizardLayoutKey.self, value: [
                    .init(region: region, frame: geometry.frame(in: .global),
                          pageCount: pageCount, isDefaultAction: isDefaultAction)
                ])
            }
        }
    }
}
