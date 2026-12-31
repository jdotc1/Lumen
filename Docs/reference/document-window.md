# Document window

The package targets macOS 27.4 directly: no `FileDocument` fallback or availability branch.

## Availability and launch

`Document`, `ReadableDocument`, `WritableDocument`, `DocumentReader`, `DocumentWriter`,
`FileWrapperDocumentReader`, `FileWrapperDocumentWriter` and `URLDocumentConfiguration` are
available on macOS 27.0, and `DocumentGroup` accepts the `Document` protocol there.
`NewDocumentButton` is available on macOS 15.0.

`DocumentLaunchView` is unavailable on macOS, so launch uses Lumen's welcome component as its own
document picker window. New and Open feed `DocumentGroup`; SwiftUI owns the real document windows
and their save, revert and close lifecycle.

## Native document window tabs

Document windows use the system's native window tabbing, with the default `.automatic` behavior
honoring the user's preference. System merge, detach and overview operate on real windows.
`LumenDocumentWindow` does not draw `LumenDocumentTabBar`; that component remains available for
in-window workspace content tabs. This keeps one selection model per document and lets the system
own save and close for each window. No global tabbing setting is changed. The system's tab bar takes
its room under the title bar, and the content keeps its own.

## Layout contract

The document inspector follows the rule every window type shares (PRINCIPLES §9), with no sidebar: the
optional inspector yields before content and restores when space returns. An explicitly hidden inspector
remains hidden, and resizing never overwrites requested visibility. Real content and the mounted
inspector occupy `HSplitView` panes using `lumenWorkspaceRegion(shown:width:)`. Available width is
measured only on the flexible, clipped outer wrapper; the root minimum sits outside that wrapper.

## Public API and Catalog example

`LumenDocumentWindow(title:isModified:onRename:inspectorPresented:minimumSize:content:inspector:statusBar:topTrailing:)`
composes `LumenUtilityWindow` with no sidebar. The title binding feeds an editable field in the
native unified top bar, beside an Unmodified/Edited indicator driven by `isModified`. The host supplies
actual document naming and edit state. With `onRename`, title clicks invoke the supplied native
rename action; without it, the title field edits the binding directly. `inspectorWidth(_:)` and `contentMinimumWidth(_:)` configure
layout. `.lumenDocumentScene()` applies the shared native window chrome. Optional region builders
can be omitted; an optional inspector visibility binding preserves explicit intent during resizing.

`WindowKind.document` uses the window-structure checker with the stable identifier
`lumen.windowStructure.document`. It requires unified placement and adds independent missing-title
and missing-modified-state findings.

The Catalog's Document Window entry opens `LumenWelcomeView`. Its closure-based actions use the
`newDocument(CatalogTextDocument())` environment action and an `NSOpenPanel` followed by
`openDocument(at:)`, with no `NewDocumentButton`. The welcome and editor publish the same typed
creation action, which the Catalog's New command uses while one of them is focused.
`CatalogTextDocument` is observable and conforms to the `Document` protocol. `FileWrapperDocumentReader<String>` and `FileWrapperDocumentWriter<String>` serialize
UTF-8 text; `apply` and `snapshot` run on the main actor. The document group creates the model
from `URLDocumentConfiguration`, then supplies it to the editor. A native window/document bridge
reports the system document title and dirty state and forwards title clicks to
`NSDocument.rename(_:)`, preserving system naming and save ownership. The Catalog provides generic
sample content.
