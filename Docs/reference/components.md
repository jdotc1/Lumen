# Component index

Every public view, control style and modifier of LumenUI and LumenIntents (315), by what it is for. Each family starts with how to choose among its members. The code is at the end of the page, and in the Catalog, where the same index has a search field and a Copy button (⌘K, then a name).

`Scripts/component-index.py` writes this page from the compiled examples in `Examples/Components`.

| Family | How to choose |
|---|---|
| [Windows](#windows) | Choose by what the window holds: one tool, a saved document, a collection to browse, a project with a bottom panel, or steps done in order. A few actions under a menu bar icon take the menu bar panel. Give each window its matching scene modifier. |
| [Welcome and About](#welcome-and-about) | Ask where the greeting appears: in a window of its own, or inside a window that has nothing open yet. The rest serve first run and identity: setup steps, tools, permissions, drops, icon, About. |
| [Splits and Panels](#splits-and-panels) | Ask what is being divided: two views that share space, document panes with tabs, lists stacked in a sidebar, or a panel that hides under the content. The rest size columns and serve those panels. |
| [Tabs](#tabs) | Ask what a tab switches. Open files are document tabs, views of one thing are a mode switcher, parts of a panel are panel tabs and pages of one box are a tabbed box. The content tab bar is the strip that holds tabs at the top of a pane. |
| [Toolbars](#toolbars) | First ask what draws the bar: `LumenTopBar` for your own, or native toolbar items. Then ask what each spot does: name the project, report or control work, go back, show panels or create something. Facts about the open document go in a status bar at the bottom. |
| [Sidebars](#sidebars) | Start with what the sidebar holds: fixed places to go to are a source list, your own content goes in titled sections (a count section when the number matters), and several panes need a switcher. To narrow rows, use the filter field for typed text and the chips for a few fixed choices. |
| [Inspectors](#inspectors) | `.lumenInspector` adds the column: put a header or summary card first, then collapsible sections. In a section, a property row shows a value, a metadata row a very long one, and an inspector row holds a control. Use the inspector pane only when the column is part of your own `HSplitView`. |
| [Lists and Tables](#lists-and-tables) | Records with columns go in a table, items people open go in a collection (grid or sortable list), and other lists are built from list rows. For special jobs there are a checklist tree, a process list and a master-detail pane. Above content, choose a page, detail or section header. |
| [Notices](#notices) | Choose by how long the message matters. A banner stays with the content it is about, a notice waits in a corner until the person deals with it, and a toast says that something is done and goes. |
| [Status and Progress](#status-and-progress) | Is there nothing to show, work going on, or a state to report? A whole pane takes an empty, loading or error state; part of one takes a progress bar, a ring or a status label, strip or menu. |
| [Buttons](#buttons) | Where does the button sit, and how much should it stand out? Words: primary, bordered, quiet or tinted. Icon only: toolbar or pane. Menu or explanation: pull-down, info or help button. |
| [Choices](#choices) | Is it on or off, or one of several? On or off: a checkbox in a form, a switch for something that takes effect at once. One of several: segments or radios to show them all, a pop-up to save room. |
| [Entry](#entry) | Ask what the person is putting in: a line of text, a number, a date or time, several items, or a key press. Take the field for that, and an editor when they build a whole list or rule. |
| [Pickers](#pickers) | Ask what is being picked: any color (color well, or a grid of them), one of the theme's hues (hue swatches in a row, or a hue button that opens them), an icon, or a font. |
| [Settings](#settings) | How many categories? Many: the sidebar settings view. A few: a tab view with the settings tab modifier. Inside each, use a pane, native controls, and a settings row where a setting needs more. |
| [Forms and Sheets](#forms-and-sheets) | A sheet frames a task that has to be finished or canceled. Inside it, group labeled controls in form sections. For the details of one item shown on a card in a window, use a field list. |
| [Search and Commands](#search-and-commands) | What is the person after? A command by name: the command palette. Text inside files: the find panel with search results. One typed value: an input palette. Keys to learn: the shortcuts sheet. |
| [Menus and Popovers](#menus-and-popovers) | A list of actions? Keep a native menu and add menu labels; use a command menu only for subtitles or keycaps in a popover. Text or controls: the popover modifier, or its content view for buttons. |
| [Text and Labels](#text-and-labels) | For a small label ask what it says: a state (badge), how many (count), which category (tag), a name with its value (pill) or what kind of thing (symbol badge). Long text: read or edit? |
| [Icons](#icons) | Is it a mark in text or a button, or a colored square that identifies something? Use a symbol for the first and an icon tile for the second. A glyph view draws one glyph at a size you set. |
| [Charts](#charts) | Ask what you have: amounts per category (bars), amounts in an order where the change matters (lines) or raw measurements whose spread matters (histogram). For more, style Swift Charts. |
| [Code and Logs](#code-and-logs) | Is it code to read, lines the app logged, or part of a disassembly? Use a listing or sample, the log console, or the listing-row, string and graph pieces. Syntax colors need the theme registry to include the code pack: `LumenRegistry(packs: [.core, .code])`. |
| [Debugging](#debugging) | What is the person looking at in the stopped program? Use the call stack list, the variable tree, the watch list, the breakpoint row, the register grid or the hex dump. For commands, use the console when people type anything, or the command field for one action with fixed inputs. |
| [Comparing Versions](#comparing-versions) | Are people reading two versions, looking back through history, or saving a new one? Use the comparison header and change stepper around your own diff, the history row, or the commit composer. The ref pill and avatar show a branch or a person outside a history row. |
| [Themes](#themes) | First give each window a root: the palette root if your app has themes, the plain root if it only needs an accent and light or dark. Then ask what should differ: color, size or row spacing, or whether people pick a theme themselves (the gallery and the editor). |
| [Depth and Motion](#depth-and-motion) | Ask what the view should seem to do. Group content on the page: a card. Float over the window: elevation. Draw the eye to one mark: glow. Change or appear: animation and transition. The other members are finishing touches: a window tint, backlit icon tiles and raised colors in dark mode. |
| [Layout Rules](#layout-rules) | Ask what must not happen to the text. To let it take more lines, use the wrapping modifier. To have layout checks watch a label, column or box, or skip fixed-size text, use those that only report. Use the offscreen modifier when you draw views into images yourself. |

## Windows

Choose by what the window holds: one tool, a saved document, a collection to browse, a project with a bottom panel, or steps done in order. A few actions under a menu bar icon take the menu bar panel. Give each window its matching scene modifier.

See also: [`LumenWelcomeView`](#lumenwelcomeview), [`.lumenSettingsScene`](#lumensettingsscene), `LumenTopBar`, [`.lumenPaletteRoot`](#lumenpaletteroot).

| Component | Use it for | Instead | In the Catalog |
|---|---|---|---|
| [`LumenUtilityWindow`](#lumenutilitywindow) | A single window for one job, with a sidebar, content, inspector and status line as you need them. | `LumenLibraryWindow` for browsing many items; `LumenWorkspaceWindow` for a bottom panel. | Utility Window |
| [`.lumenUtilityScene`](#lumenutilityscene) | The scene setup for a utility window: no separate title bar, and a minimum size from its content. Part of [`LumenUtilityWindow`](#lumenutilitywindow). |  | Utility Window |
| [`LumenWorkspaceWindow`](#lumenworkspacewindow) | A project window with a sidebar, a main editor, an inspector and a bottom panel that hide. | `LumenUtilityWindow` for a tool with no bottom panel; `LumenDocumentWindow` for one file. | Binary Inspector Window |
| [`.lumenWorkspaceScene`](#lumenworkspacescene) | The scene setup for a workspace window: a compact top bar and a minimum size from its content. Part of [`LumenWorkspaceWindow`](#lumenworkspacewindow). |  | Split Workspace Window, Binary Inspector Window |
| [`LumenDocumentWindow`](#lumendocumentwindow) | A window of a document-based app, with the document's name and edited state in the title bar. | `LumenUtilityWindow` when there is no file that the person opens and saves. | Document Window |
| [`.lumenDocumentScene`](#lumendocumentscene) | The scene setup for a `DocumentGroup`, which keeps the system's window tabs. Part of [`LumenDocumentWindow`](#lumendocumentwindow). |  | Document Window |
| [`LumenLibraryWindow`](#lumenlibrarywindow) | Browsing a collection such as photos or books, with a list of sources and details of the choice. | `LumenUtilityWindow` for a tool that isn't about picking items from a collection. | Library Window |
| [`.lumenLibraryScene`](#lumenlibraryscene) | The scene setup for a library window: no separate title bar, and a minimum size from its content. Part of [`LumenLibraryWindow`](#lumenlibrarywindow). |  | Library Window |
| [`LumenMenuBarPanel`](#lumenmenubarpanel) | A small panel that opens from a menu bar icon, with your content above Settings and Quit. | `LumenUtilityWindow` for work that needs a real window. | Menu Bar Panel |
| [`LumenWizardWindow`](#lumenwizardwindow) | Setup or installation done in ordered pages, with Go Back, Continue and Cancel. | `LumenWizardStep` for one choice in a sheet; `LumenSheet` for a single form. | Wizard Window |
| [`.lumenWizardScene`](#lumenwizardscene) | The scene setup for a wizard window: a titled window that can't shrink below the wizard. Part of [`LumenWizardWindow`](#lumenwizardwindow). |  | Wizard Window |
| [`LumenWizardSummary`](#lumenwizardsummary) | The last page of a wizard, listing what was chosen before the person finishes. Part of [`LumenWizardWindow`](#lumenwizardwindow). |  | Wizard Window |
| [`.lumenWizardPreferredSize`](#lumenwizardpreferredsize) | A wizard that should open larger than its minimum size. Part of [`LumenWizardWindow`](#lumenwizardwindow). |  |  |
| [`.lumenWindowChrome`](#lumenwindowchrome) | A themed title bar in a window that doesn't get one from `.lumenPaletteRoot`. | `.lumenPaletteRoot` in most apps, because it adds the same title bar itself. | Workspace Window |
| [`LumenTitlebarBackground`](#lumentitlebarbackground) | Coloring a top bar that you draw yourself under a hidden title bar, as a title bar would be. | `.lumenWindowChrome` when the window has the system toolbar. | Workspace |
| [`LumenWindowDragArea`](#lumenwindowdragarea) | Letting people drag or double-click a title bar that you draw yourself, like a real one. | `LumenTopBar` for a ready top bar, which already handles this. |  |
| [`.lumenPreservesExpandedToolbar`](#lumenpreservesexpandedtoolbar) | A window that must keep a two-row system toolbar, which Lumen otherwise makes a single row. |  |  |
| [`.lumenKeepsWindowFrame`](#lumenkeepswindowframe) | A window whose size and place your app saves and sets itself, so that it comes back exactly as it was. |  |  |

## Welcome and About

Ask where the greeting appears: in a window of its own, or inside a window that has nothing open yet. The rest serve first run and identity: setup steps, tools, permissions, drops, icon, About.

See also: [`LumenWizardWindow`](#lumenwizardwindow), [`LumenEmptyHero`](#lumenemptyhero), [`LumenIconTile`](#lumenicontile), [`LumenEmptyState`](#lumenemptystate).

| Component | Use it for | Instead | In the Catalog |
|---|---|---|---|
| [`LumenWelcomeView`](#lumenwelcomeview) | The content of a welcome window shown before anything is open, with main actions and recents. | `LumenWelcomePanel` for a greeting inside a window that is already open. | Welcome, Welcome Window, Document Welcome Window |
| [`LumenWelcomePanel`](#lumenwelcomepanel) | Greeting people by your app's name inside a window that has nothing open yet. | `LumenEmptyHero` when one main button should stand out; `LumenWelcomeView` for its own window. | States & Rows |
| [`.lumenWelcomeMinimumSize`](#lumenwelcomeminimumsize) | A welcome window that needs a minimum size other than the usual 700 by 440 points. Part of [`LumenWelcomeView`](#lumenwelcomeview). |  |  |
| [`.lumenWelcomeRecentColumnWidth`](#lumenwelcomerecentcolumnwidth) | A wider or narrower list of recents, for example when file paths are long. Part of [`LumenWelcomeView`](#lumenwelcomeview). |  |  |
| [`LumenAboutCommands`](#lumenaboutcommands) | Replacing the About menu item so its panel shows your copyright line, link and credits. |  |  |
| [`LumenStarfield`](#lumenstarfield) | A slowly drifting field of stars behind a launch or title screen that you design yourself. | `LumenWelcomeView` or `LumenEmptyHero` when you want a ready screen; both have it. | Welcome, Welcome Window |
| [`LumenAppIcon`](#lumenappicon) | Showing a large app icon made from a symbol when you have no icon artwork. | `LumenIconTile` for a small tile in a row, header or list. | Components |
| [`LumenWizardStep`](#lumenwizardstep) | A step in a sheet where the person picks one of a few things and goes to the next step. | `LumenWizardWindow` for a whole setup with pages of any content. | Forms & Controls |
| [`LumenPermissionsGrid`](#lumenpermissionsgrid) | Editing Unix file permissions as checkboxes or as an octal number. |  | Forms & Controls |
| [`LumenManagedToolRow`](#lumenmanagedtoolrow) | A helper tool that your app can install, listed with its version and a menu of actions. | `LumenIntegrationRow` for one people switch on; `LumenItemCard` for things to browse. | Forms & Controls |
| [`LumenDropZone`](#lumendropzone) | Marking where people can drag files or items, in a place where your code takes the drop. | `LumenEmptyState` for an empty area that doesn't accept drops. | Workspace Window |

## Splits and Panels

Ask what is being divided: two views that share space, document panes with tabs, lists stacked in a sidebar, or a panel that hides under the content. The rest size columns and serve those panels.

See also: [`LumenWorkspaceWindow`](#lumenworkspacewindow), [`LumenMasterDetail`](#lumenmasterdetail), [`LumenPanelTabs`](#lumenpaneltabs), [`LumenPanelToggles`](#lumenpaneltoggles).

| Component | Use it for | Instead | In the Catalog |
|---|---|---|---|
| [`.lumenBottomPanel`](#lumenbottompanel) | A console or log under the main view that can be hidden and resized by dragging. | `LumenProportionalSplit` when both parts always show and keep their shares. | Workspace Window, Split Workspace Window, Binary Inspector Window |
| [`.lumenSidebarColumn`](#lumensidebarcolumn) | The sidebar column of a split view that you lay out yourself, with the sidebar background. | `.lumenColumn` for any other column. | Split Workspace Window |
| [`.lumenColumn`](#lumencolumn) | Giving a column of an `HSplitView` a minimum width, so the window can't squeeze it away. | `.lumenSidebarColumn` for the sidebar. | Split Workspace Window |
| [`LumenProportionalSplit`](#lumenproportionalsplit) | Two views with a draggable divider that keep their share of the space as the window resizes. | `.lumenBottomPanel` for a part that hides; `.lumenColumn` for set column widths. | Components |
| [`LumenSplitEditor`](#lumenspliteditor) | Working on several documents side by side, each pane with its own tabs. | `LumenDocumentTabBar` for one set of tabs without splits. | Workspace |
| [`LumenStackedSidebar`](#lumenstackedsidebar) | Two or more lists that share one sidebar, each with a header that collapses it. | `LumenSidebarSwitcher` to show one at a time; `LumenSidebarSection` for plain groups. | Workspace |
| [`LumenPanelBar`](#lumenpanelbar) | The header of a panel, with its name, its current state and the actions that apply to it. | `LumenPanelTabs` to switch views in a panel; `LumenStatusStrip` above a code pane. | Binary Inspector Window, Split Workspace Window |
| [`LumenPanelDeckControls`](#lumenpaneldeckcontrols) | Choosing which of several bottom panels to show, from a status bar that stays visible. | `LumenPanelTabs` for tabs inside the panel; `LumenPanelToggles` when there is only one. | States & Rows |
| [`.lumenPanelCommands`](#lumenpanelcommands) | Letting the View menu show and hide the panels of a window that you lay out yourself. | `LumenWorkspaceWindow` or another window type, which does this for its own panels. | Workspace Window, Split Workspace Window |
| [`.lumenPaneCommands`](#lumenpanecommands) | Putting each pane of your sidebar in the View menu, with Command-1, Command-2 and so on. | `.lumenPanelCommands` to show or hide whole regions. | Workspace Window |
| [`.lumenColumnContent`](#lumencolumncontent) | Having Lumen's layout checks report content that is wider than a column you built. | `.lumenColumn` when you need to set the column's width. | Binary Inspector Window, Library Window |

## Tabs

Ask what a tab switches. Open files are document tabs, views of one thing are a mode switcher, parts of a panel are panel tabs and pages of one box are a tabbed box. The content tab bar is the strip that holds tabs at the top of a pane.

See also: [`LumenSplitEditor`](#lumenspliteditor), [`LumenSegmentedControl`](#lumensegmentedcontrol), [`LumenSidebarSwitcher`](#lumensidebarswitcher), [`.lumenSettingsTab`](#lumensettingstab).

| Component | Use it for | Instead | In the Catalog |
|---|---|---|---|
| [`LumenDocumentTabBar`](#lumendocumenttabbar) | Several open files or pages that people switch between and close. | `LumenSplitEditor` for side-by-side panes that each have tabs. | Workspace Window |
| [`LumenModeSwitcher`](#lumenmodeswitcher) | A few ways of viewing the same content, such as list, grid and map. | `LumenSegmentedControl` for a choice in a form; `LumenPanelTabs` to switch panel content. | Debugger, Editor, Sheets & Settings, Split Workspace Window, Binary Inspector Window |
| [`.lumenModeSwitcherPlacement`](#lumenmodeswitcherplacement) | A switcher that takes toolbar colors while it sits in a pane, or pane colors in a top bar. Part of [`LumenModeSwitcher`](#lumenmodeswitcher). |  |  |
| [`LumenContentTabBar`](#lumencontenttabbar) | The strip at the top of a pane that holds its view switcher or document tabs. | `LumenDocumentTabBar` alone when the pane has only file tabs and no extra buttons. | Split Workspace Window, Binary Inspector Window |
| [`LumenPanelTabs`](#lumenpaneltabs) | Switching what a side or bottom panel shows, with an icon on each tab. | `LumenDocumentTabBar` for things people close; `LumenSidebarSwitcher` in a sidebar. | Workspace Window |
| [`LumenTabbedBox`](#lumentabbedbox) | Splitting one group of settings or details into a few named pages inside a box or sheet. | `.lumenSettingsTab` for the top-level tabs of a Settings window. | Forms & Controls |
| [`LumenTabOverview`](#lumentaboverview) | A grid of thumbnails of every open tab, so people can pick one by how it looks. | `LumenDocumentTabBar` for everyday switching. | Browse |

## Toolbars

First ask what draws the bar: `LumenTopBar` for your own, or native toolbar items. Then ask what each spot does: name the project, report or control work, go back, show panels or create something. Facts about the open document go in a status bar at the bottom.

See also: [`LumenWorkspaceWindow`](#lumenworkspacewindow), [`LumenInspectorToggle`](#lumeninspectortoggle), [`LumenPanelBar`](#lumenpanelbar), [`.lumenToolbarIcon`](#lumentoolbaricon-lumentoolbariconbuttonstyle).

| Component | Use it for | Instead | In the Catalog |
|---|---|---|---|
| [`.lumenTopBar`](#lumentopbar) | A window that needs its own top bar, with leading, center and trailing content. | `LumenWorkspaceWindow` or another window type when one fits; each makes its own bar. | Split Workspace Window |
| `LumenTopBar` | The bar itself: what goes at the start, in the middle and at the end of the window's top. Part of [`.lumenTopBar`](#lumentopbar). |  | Split Workspace Window |
| [`.lumenTopBarPlacement`](#lumentopbarplacement) | Putting the bar under the window buttons instead of on the same row as them. Part of [`.lumenTopBar`](#lumentopbar). |  |  |
| [`LumenToolbarIdentity`](#lumentoolbaridentity) | Telling people which project, library or file the window is showing, at the start of a bar. | `LumenToolbarBreadcrumb` when the place has several levels. | Workspace, Utility Window, Library Window, Split Workspace Window, Binary Inspector Window |
| [`LumenStatusBar`](#lumenstatusbar) | Small facts and settings about the open document, such as line number or encoding. | `.lumenFloatingStatus` to float over the content; `LumenStatusStrip` above a code pane. | Workspace Window |
| [`LumenTaskCluster`](#lumentaskcluster) | Buttons that start and stop long work, such as Run and Stop, kept together in a toolbar. | `LumenToolbarGroup` for related buttons that don't start or stop work. | Workspace, Split Workspace Window, Binary Inspector Window |
| [`LumenToolbarStatus`](#lumentoolbarstatus) | Progress or a result in a top bar that should take no room while nothing is happening. | `LumenActivityStatus` for a status that stays visible, idle included. | Workspace, Split Workspace Window, Binary Inspector Window |
| [`LumenActivityStatus`](#lumenactivitystatus) | Saying at all times what the app is doing, whether ready, working, done or failed. | `LumenToolbarStatus` in a top bar, where an idle app should show nothing. | Toolbar, Workspace |
| [`LumenPanelToggles`](#lumenpaneltoggles) | Buttons that show and hide the window's sidebar, bottom panel and inspector. | `LumenPanelToggle` for a single region placed on its own. | Workspace Window, Split Workspace Window |
| [`LumenPanelToggle`](#lumenpaneltoggle) | One button that shows and hides one region, placed where you want it. | `LumenPanelToggles` for several at once; `LumenInspectorToggle` for an inspector. | Workspace |
| [`LumenNewItemButton`](#lumennewitembutton) | The plus button that creates a new tab, document or item from a top bar. |  | Workspace Window, Split Workspace Window |
| [`.lumenLaunchMenu`](#lumenlaunchmenu) | Letting a button offer several kinds of thing to create, each with a large icon. | `LumenToolbarIconMenu` for a short native menu of commands. | Workspace Window, Split Workspace Window, Binary Inspector Window |
| `LumenLaunchMenu` | The same list of things to create, for an app that shows it in its own popover or panel. Part of [`.lumenLaunchMenu`](#lumenlaunchmenu). |  | Workspace Window, Split Workspace Window, Binary Inspector Window |
| [`LumenWorkspaceToolbar`](#lumenworkspacetoolbar) | The start of a project window's bar, with the project's name and the controls that run it. | `LumenToolbarIdentity` alone when there is nothing to run. | Split Workspace Window, Binary Inspector Window |
| [`LumenNavigationButtons`](#lumennavigationbuttons) | Back and Forward buttons for an app where people move through places they have visited. |  |  |
| [`LumenToolbarGroup`](#lumentoolbargroup) | Setting related toolbar buttons close together so they read as one group. | `LumenNavigationButtons` for Back and Forward; `LumenTaskCluster` for start and stop. |  |
| [`LumenToolbarIconMenu`](#lumentoolbariconmenu) | A toolbar button that opens a menu and looks like the other toolbar buttons. | `.lumenLaunchMenu` for large choices of what to create. | Library Window |
| [`LumenToolbarIcon`](#lumentoolbaricon) | Giving the toolbar button look to something that isn't a button or menu, like a drag handle. | `.lumenToolbarIcon` for an ordinary button; `LumenToolbarIconMenu` for a menu. |  |
| [`LumenToolbarDivider`](#lumentoolbardivider) | A slanted line between two groups in a bar you lay out yourself. | `LumenWorkspaceToolbar` when the groups are project, run controls and setting. | Workspace, Split Workspace Window, Binary Inspector Window |
| [`LumenToolbarBreadcrumb`](#lumentoolbarbreadcrumb) | Showing where the person is as a path of levels in the toolbar, with running work after it. | `LumenToolbarIdentity` for a single name with a subtitle. | Workspace Window, Workspace |
| [`.lumenToolbarDimming`](#lumentoolbardimming) | Your own view in a toolbar that should turn gray when its window is inactive. |  |  |
| [`.lumenToolbarPlatter`](#lumentoolbarplatter) | A native toolbar item that should sit bare on the bar, without the system's glass bubble. |  | Workspace Window |
| [`.lumenChromeStyle`](#lumenchromestyle) | Choosing for one window between system glass and Lumen's own painted bars. |  |  |
| [`LumenAddressField`](#lumenaddressfield) | Typing a hexadecimal memory address to jump to, in a debugger or binary viewer. | `LumenNumberField` for an ordinary number. | Split Workspace Window, Binary Inspector Window |
| [`.lumenBarItem`](#lumenbaritem) | Having Lumen's layout checks watch a label in a bar you built, to catch it being cut off. |  |  |

## Sidebars

Start with what the sidebar holds: fixed places to go to are a source list, your own content goes in titled sections (a count section when the number matters), and several panes need a switcher. To narrow rows, use the filter field for typed text and the chips for a few fixed choices.

See also: [`LumenStackedSidebar`](#lumenstackedsidebar), [`.lumenSidebarColumn`](#lumensidebarcolumn), [`LumenListRow`](#lumenlistrow), [`LumenSectionHeader`](#lumensectionheader).

| Component | Use it for | Instead | In the Catalog |
|---|---|---|---|
| [`LumenSourceList`](#lumensourcelist) | A sidebar of places to go to, one of them selected, that also works with the arrow keys. | `LumenSidebarSection` for your own rows; `LumenTable` for records with several columns. | Utility Window, Library Window, Split Workspace Window |
| [`.lumenSidebarBackground`](#lumensidebarbackground) | A sidebar or list that should have the theme's solid color instead of the system's gray glass. | `.lumenSidebarColumn` when the sidebar is a split view column that also needs its widths. | Search & Navigation, Components, Workspace Window, Editor, Workspace, Data & Git |
| [`.lumenSidebarToggle`](#lumensidebartoggle) | The show and hide sidebar button of a `NavigationSplitView`, drawn like other Lumen buttons. |  |  |
| [`LumenSidebarSection`](#lumensidebarsection) | A titled block of your own sidebar rows or other content, with optional buttons by the title. | `LumenSidebarCountSection` to show how many there are; `LumenSectionHeader` for a title only. | Workspace Window |
| `LumenSidebarActions` | The small buttons beside a section title; you get them by passing `actions:` to the section. Part of [`LumenSidebarSection`](#lumensidebarsection). |  | Workspace Window |
| [`LumenSidebarCountSection`](#lumensidebarcountsection) | A sidebar group whose size matters, with one line saying what will appear while it is empty. | `LumenSidebarSection` when a count means nothing or the title needs buttons. | Components, Binary Inspector Window |
| [`LumenSidebarHeader`](#lumensidebarheader) | Naming, at the top of a sidebar, the project or library that everything below belongs to. | `LumenToolbarIdentity` for a name in the toolbar; `LumenInspectorHeader` for a selection. | Split Workspace Window, Binary Inspector Window |
| [`LumenFilterField`](#lumenfilterfield) | Narrowing the rows already on screen by what the person types. | `LumenFilterChips` for a few fixed choices; `LumenSearchResults` for search hits. | Library Window, Workspace Window |
| [`LumenFilterChips`](#lumenfilterchips) | Narrowing a list by one of a few fixed choices that stay in view, such as All or Favorites. | `LumenFilterField` for typed text; `LumenSegmentedControl` to choose a setting or a view. | Search & Navigation, Library Window |
| [`LumenSidebarSwitcher`](#lumensidebarswitcher) | A row of icons that changes which pane the sidebar shows, such as files, search or outline. | `LumenStackedSidebar` to see several at once; `LumenSourceList` to choose what the main area shows. | Workspace Window, States & Rows, Binary Inspector Window |
| [`LumenSidebarPaneGrid`](#lumensidebarpanegrid) | Letting people choose, from all your sidebar panes, which ones the switcher offers. | `LumenSidebarSwitcher` to move between the panes already chosen. | Workspace |
| [`.lumenSidebarRowInset`](#lumensidebarrowinset) | A sidebar row whose highlight stays in from the edges while clicks count across the column. Part of [`LumenListRow`](#lumenlistrow). |  | Binary Inspector Window |

## Inspectors

`.lumenInspector` adds the column: put a header or summary card first, then collapsible sections. In a section, a property row shows a value, a metadata row a very long one, and an inspector row holds a control. Use the inspector pane only when the column is part of your own `HSplitView`.

See also: [`LumenUtilityWindow`](#lumenutilitywindow), [`LumenDocumentWindow`](#lumendocumentwindow), [`.lumenPanelCommands`](#lumenpanelcommands), [`LumenStatusRow`](#lumenstatusrow).

| Component | Use it for | Instead | In the Catalog |
|---|---|---|---|
| [`.lumenInspector`](#lumeninspector) | A column on the trailing side of a view, for details of the selection, that can be hidden. | `LumenInspectorPane` in an `HSplitView`; `LumenUtilityWindow`, which has its own column. |  |
| [`LumenInspectorHeader`](#lumeninspectorheader) | Saying at the top of an inspector which item it is describing, by name and kind. | `LumenInspectorSummary` when there is an identifier to copy, a link or counts to show. | Utility Window, Document Window, Split Workspace Window |
| [`LumenInspectorSection`](#lumeninspectorsection) | A group of related details or controls in an inspector that the person can collapse. | `LumenSettingsCard` for app settings; `LumenSidebarSection` in a sidebar. | Utility Window, Document Window, Library Window, Split Workspace Window, Binary Inspector Window |
| [`LumenPropertyRow`](#lumenpropertyrow) | One labeled value to read in an inspector or popover, with a Copy button on hover. | `LumenMetadataRow` for hashes and long paths; `LumenInspectorRow` to change a value. | Popovers, Components, Binary Inspector Window |
| [`LumenInspectorRow`](#lumeninspectorrow) | A labeled control, such as a picker or a switch, that changes the selected item. | `LumenPropertyRow` to only show a value; `LumenSettingsRow` in Settings. | Utility Window, Document Window, Library Window |
| [`LumenMetadataRow`](#lumenmetadatarow) | A long value that must be shown whole and copied exactly, such as a checksum or file path. | `LumenPropertyRow` for short values and words. | Components |
| [`.lumenInspectorEmptyState`](#lumeninspectoremptystate) | One centered message in place of the whole inspector while nothing is selected. | `LumenEmptyState` for an empty main area or list. | Binary Inspector Window |
| [`LumenInspectorSummary`](#lumeninspectorsummary) | The top of an inspector when the selection has an identifier to copy, a link or counts. | `LumenInspectorHeader` when a name and kind are enough. | Editor, Binary Inspector Window |
| [`LumenStatsCard`](#lumenstatscard) | A few related counts side by side, such as how many photos, videos and albums there are. | `LumenStatCell` for one count in your own layout; `LumenBarChart` to compare many. | Split Workspace Window, Binary Inspector Window |
| [`LumenStatCell`](#lumenstatcell) | One large number with a small label under it, placed in your own layout. | `LumenStatsCard` for several counts together on a card. | Split Workspace Window, Binary Inspector Window |
| [`LumenReferenceRow`](#lumenreferencerow) | A clickable place that refers to the current item, such as a line in a file that links to it. | `LumenListRow` for an ordinary item with an icon and a name. | Debugger, Editor, Data & Git, Binary Inspector Window |
| [`LumenInspectorToggle`](#lumeninspectortoggle) | Showing and hiding an inspector from the toolbar, with the Option-Command-I shortcut. | `LumenPanelToggle` or `LumenPanelToggles` for other side and bottom panels. |  |
| [`LumenInspectorPane`](#lumeninspectorpane) | An inspector that is one column of your own `HSplitView`, shown by including it or not. | `.lumenInspector` for the usual system inspector column. | Split Workspace Window |
| [`LumenInspector`](#lumeninspector) | Making the inspector column yourself, for example with SwiftUI's own `.inspector` modifier. | `.lumenInspector`, which already includes it, so don't put one inside the other. | Utility Window, Document Window |

## Lists and Tables

Records with columns go in a table, items people open go in a collection (grid or sortable list), and other lists are built from list rows. For special jobs there are a checklist tree, a process list and a master-detail pane. Above content, choose a page, detail or section header.

See also: [`LumenSourceList`](#lumensourcelist), [`LumenSettingsCard`](#lumensettingscard), [`LumenListEditor`](#lumenlisteditor), [`LumenVariableTree`](#lumenvariabletree).

| Component | Use it for | Instead | In the Catalog |
|---|---|---|---|
| [`LumenListRow`](#lumenlistrow) | A line with an icon, a name and optionally a detail or count, in a list you lay out yourself. | `LumenSourceList` for a selectable sidebar; `LumenTable` when rows have columns. | States & Rows, Conformance, Binary Inspector Window |
| [`LumenTable`](#lumentable) | Records compared column by column, with one or several selected, such as tracks or files. | `LumenListRow` for one value per line; `LumenCollection` for items people open. | Utility Window, Forms & Controls |
| [`LumenOutline`](#lumenoutline) | Groups inside groups, such as folders, chapters or steps, in columns or as rows alone. | `LumenSourceList` for a sidebar with one level; `LumenTable` for records without groups. | Outline |
| [`LumenTableText`](#lumentabletext) | Text in a cell you build yourself, cut short and given a help tag like the text columns. Part of [`LumenTable`](#lumentable). | `LumenTableColumn.text` for a column that holds only text. | Utility Window, Forms & Controls |
| [`LumenSectionHeader`](#lumensectionheader) | A small title over a group of content, with room for a button or badge at its end. | `LumenSidebarSection` in a sidebar; `LumenInspectorSection` in an inspector. | Components, Forms & Controls, Data & Git, Browse, States & Rows |
| [`LumenPageHeader`](#lumenpageheader) | Titling a page or main pane, with a line of explanation and the page's own buttons. | `LumenDetailHeader` for one item's page; `LumenPanelBar` for the top of a panel. |  |
| [`LumenCollection`](#lumencollection) | Items people browse and double-click to open, as a grid of icons or a sortable list. | `LumenTable` for columns you define; `LumenCarousel` for one row of featured cards. | Browse, Library Window |
| [`LumenCollectionControls`](#lumencollectioncontrols) | Buttons and a slider that let people switch between grid and list and resize the icons. Part of [`LumenCollection`](#lumencollection). |  | Browse |
| [`LumenStatusRow`](#lumenstatusrow) | A line such as "Location: ~/Music" that states a fact, with an optional button to act on it. | `LumenPropertyRow` in an inspector; `LumenSettingsStatusRow` in Settings. | Forms & Controls |
| [`LumenMasterDetail`](#lumenmasterdetail) | A settings pane where picking an entry in a short grouped list shows its options beside it. | `LumenSourceList` in a split view for a window's own sidebar. | Forms & Controls |
| [`LumenChecklistTree`](#lumenchecklisttree) | Choosing which files in nested folders to include, where ticking a folder ticks all inside. | `LumenCheckboxGrid` for a flat set of options. | Data & Git |
| [`LumenOutlineControls`](#lumenoutlinecontrols) | Buttons above your own outline to switch tree or flat list, set the open depth and sort. | `LumenCollectionControls` to switch a collection between grid and list. | Data & Git |
| [`LumenDetailHeader`](#lumendetailheader) | Introducing one item on its own page, such as an add-on, with its facts and a main action. | `LumenPageHeader` for a plain page title; `LumenInspectorHeader` in an inspector. | Browse, Library Window |
| [`LumenCarousel`](#lumencarousel) | Showing a few featured cards in one row that scrolls sideways, as a store front does. | `LumenCollection` when people need to see, sort or select all the items. | Browse |
| [`LumenItemCard`](#lumenitemcard) | Offering things people can install, such as themes or add-ons, as cards to browse. | `LumenManagedToolRow` for a helper tool in settings; `LumenCollection` for own files. | Browse |
| [`LumenProcessList`](#lumenprocesslist) | Picking a running process, for example one for a debugging tool to attach to. | `LumenTable` for other records with several facts each. | Sheets & Settings |
| [`.lumenRowBackground`](#lumenrowbackground) | A row with your own layout that should look selected, hovered or focused as list rows do. | `LumenListRow` when an icon, name, detail and trailing item are enough. |  |

## Notices

Choose by how long the message matters. A banner stays with the content it is about, a notice waits in a corner until the person deals with it, and a toast says that something is done and goes.

See also: [`LumenErrorState`](#lumenerrorstate), [`LumenEmptyState`](#lumenemptystate), [`.lumenFloatingStatus`](#lumenfloatingstatus).

| Component | Use it for | Instead | In the Catalog |
|---|---|---|---|
| [`LumenBanner`](#lumenbanner) | A message about the page or pane under it that stays until its cause is gone or it is closed. | `.lumenToasts` for something that is over; `LumenErrorState` when there is nothing else to show. | Overview, States & Rows |
| [`.lumenNotices`](#lumennotices) | Messages that wait in the top trailing corner of a window until the person acts on them. | `.lumenToasts` when there is nothing to decide. | Data & Git |
| `LumenNoticeCard` | One such message, for an app that places the card itself. Part of [`.lumenNotices`](#lumennotices). |  | Data & Git |
| [`.lumenToasts`](#lumentoasts) | Saying briefly that something is done, with an optional Undo, without stopping the person. | `LumenBanner` for something that is still true; `.lumenNotices` for something to decide. | States & Rows |
| `.lumenToastWidth` | Toasts that need to be wider or narrower in one window, set after `.lumenToasts`. Part of [`.lumenToasts`](#lumentoasts). |  |  |

## Status and Progress

Is there nothing to show, work going on, or a state to report? A whole pane takes an empty, loading or error state; part of one takes a progress bar, a ring or a status label, strip or menu.

See also: [`LumenBanner`](#lumenbanner), [`.lumenToasts`](#lumentoasts), [`LumenWelcomePanel`](#lumenwelcomepanel), [`LumenActivityStatus`](#lumenactivitystatus), [`LumenStatusBar`](#lumenstatusbar).

| Component | Use it for | Instead | In the Catalog |
|---|---|---|---|
| [`LumenEmptyState`](#lumenemptystate) | A pane, list or sidebar section that has nothing in it and should say why or what to do next. | `LumenEmptyHero` when nothing is open at all; `LumenErrorState` when something failed. | Components, Data & Git, Workspace Window, Split Workspace Window, Binary Inspector Window |
| [`LumenLoadingState`](#lumenloadingstate) | A pane that has nothing to show until some work finishes. | `LumenProgressBar` or `LumenProgressRing` when the pane keeps its content during the work. | States & Rows |
| [`LumenErrorState`](#lumenerrorstate) | A pane that could not load or finish its work, so there is nothing else to show in it. | `LumenBanner` when the content is still there. | States & Rows |
| [`LumenProgressBar`](#lumenprogressbar) | Work going on inside a row, card or pane, shown as a line, whether or not you know how far. | `LumenProgressRing` for a small round mark; `LumenLoadingState` for a whole pane. | Components, Motion, Utility Window |
| [`LumenProgressRing`](#lumenprogressring) | Work going on where there is only room for a small mark, such as beside a title in a row. | `LumenProgressBar` when there is width for a line. | Components |
| [`LumenJobList`](#lumenjoblist) | Work your app has queued, is doing or has done, a row a job, with cancel, retry and remove. | `LumenProgressBar` for one piece of work; `LumenLoadingState` for a pane with nothing else. | States & Rows |
| [`LumenStatusLabel`](#lumenstatuslabel) | The current state of something that can change, such as Ready, Running or Failed. | `LumenBadge` for a fact such as Draft; `LumenStatusStrip` for a whole row over a pane. |  |
| [`LumenEmptyHero`](#lumenemptyhero) | A window with nothing open that should say what is missing, with one main button. | `LumenWelcomePanel` to greet with your app's name; `LumenEmptyState` for an empty list. | States & Rows, Binary Inspector Window |
| [`LumenStatusStrip`](#lumenstatusstrip) | A row over a code or text pane with its source control, state, warnings and icon buttons. | `LumenStatusLabel` for the state alone; `LumenStatusBar` for the bar under an editor. | Editor, Binary Inspector Window |
| [`LumenStatusMenu`](#lumenstatusmenu) | A setting shown in a status bar that the person changes by clicking it, such as the encoding. | `LumenPopUp` for the same choice in a form. | Workspace Window |
| [`.lumenFloatingStatus`](#lumenfloatingstatus) | A few facts floating over the bottom corner of an editor, with a shorter set when narrow. | `LumenStatusBar` when the status should have a bar of its own. | Workspace |
| [`.lumenStatePlacement`](#lumenstateplacement) | Loading, error and empty states side by side that should line up at the top, not be centered. |  | States & Rows |
| [`.lumenEmptyMessage`](#lumenemptymessage) | Your own sentence for when one of Lumen's lists, such as the log console, has nothing. | `LumenEmptyState` for an empty view you build yourself. |  |
| [`.lumenStatusSymbol`](#lumenstatussymbol) | An icon that shows a state and should animate into the next one when the state changes. | `.lumenNumericText` for a number that changes. | Motion |

## Buttons

Where does the button sit, and how much should it stand out? Words: primary, bordered, quiet or tinted. Icon only: toolbar or pane. Menu or explanation: pull-down, info or help button.

See also: [`LumenToolbarIconMenu`](#lumentoolbariconmenu), [`LumenNewItemButton`](#lumennewitembutton), [`LumenPopUp`](#lumenpopup).

| Component | Use it for | Instead | In the Catalog |
|---|---|---|---|
| [`.lumenPrimary`](#lumenprimary-lumenprimarybuttonstyle), [`LumenPrimaryButtonStyle`](#lumenprimary-lumenprimarybuttonstyle) | The one main action of a bar, pane or window, so use it no more than once in each. | `.lumenBordered` or `.lumenQuiet` for every other action beside it. | Utility Window, Library Window, Document Window, Wizard Window |
| [`.lumenBordered`](#lumenbordered-lumenborderedbuttonstyle), [`LumenBorderedButtonStyle`](#lumenbordered-lumenborderedbuttonstyle) | An ordinary button with a visible edge, often one that opens a popover, panel or sheet. | `.lumenPrimary` for the main action; `.lumenQuiet` when it should not draw attention. | Popovers, Menus |
| [`.lumenQuiet`](#lumenquiet-lumenquietbuttonstyle), [`LumenQuietButtonStyle`](#lumenquiet-lumenquietbuttonstyle) | A secondary action such as Cancel or Later beside a primary one, with no fill until hover. | `.lumenBordered` when it needs a visible edge to be found. |  |
| [`.lumenPanelIcon`](#lumenpanelicon-lumenpaneliconbuttonstyle), [`LumenPanelIconButtonStyle`](#lumenpanelicon-lumenpaneliconbuttonstyle) | An icon button inside a pane, header or row, including one that stays lit while it is on. | `.lumenToolbarIcon` for a button in the window's toolbar. |  |
| [`.lumenToolbarIcon`](#lumentoolbaricon-lumentoolbariconbuttonstyle), [`LumenToolbarIconButtonStyle`](#lumentoolbaricon-lumentoolbariconbuttonstyle) | An icon button in the window's toolbar. | `.lumenPanelIcon` for an icon button inside a pane, tab strip or card. | Utility Window, Library Window |
| [`.lumenTinted`](#lumentinted-lumentintedbuttonstyle), [`LumenTintedButtonStyle`](#lumentinted-lumentintedbuttonstyle) | A small action inside a panel that should be noticed without being the main action. | `.lumenPrimary` for the main action; `.lumenBordered` for a neutral button. |  |
| [`.lumenPlain`](#lumenplain-lumenplainbuttonstyle), [`LumenPlainButtonStyle`](#lumenplain-lumenplainbuttonstyle) | A button whose label you draw yourself, such as a tile or a row, with no fill or edge added. | `.lumenPanelIcon` for an ordinary icon button, which also shows hover. | Split Workspace Window, Binary Inspector Window |
| [`LumenPullDownButton`](#lumenpulldownbutton) | An icon that opens a menu of actions, such as Add or More. | `LumenPopUp` to choose a value; `LumenToolbarIconMenu` for a menu in a toolbar. | Menus, Forms & Controls |
| [`LumenInfoButton`](#lumeninfobutton) | An explanation with a heading, one click away beside a setting, status or column header. | `LumenHelpButton` for a short note with no heading. | Popovers |
| [`LumenHelpButton`](#lumenhelpbutton) | A round question mark beside a setting that opens a sentence or two of help. | `LumenInfoButton` when the explanation needs a heading. | Forms & Controls |
| [`.lumenFocusRing`](#lumenfocusring) | Showing keyboard focus on a plain or custom-drawn button or menu, after its button style. |  | Split Workspace Window |
| [`.lumenCompactControl`](#lumencompactcontrol) | A quiet filled background with a thin edge for a small control of your own in a header. | `.lumenBordered` for an ordinary button. |  |

## Choices

Is it on or off, or one of several? On or off: a checkbox in a form, a switch for something that takes effect at once. One of several: segments or radios to show them all, a pop-up to save room.

See also: [`LumenModeSwitcher`](#lumenmodeswitcher), [`LumenStatusMenu`](#lumenstatusmenu), [`LumenSlider`](#lumenslider).

| Component | Use it for | Instead | In the Catalog |
|---|---|---|---|
| [`.lumenCheckbox`](#lumencheckbox-lumencheckboxstyle), [`LumenCheckboxStyle`](#lumencheckbox-lumencheckboxstyle) | An option in a form or list that is on or off, with its words beside the box. | `LumenSwitch` for turning a whole feature on or off. | Forms & Controls, Wizard Window, Menu Bar Panel |
| [`LumenSwitch`](#lumenswitch) | Turning a feature on or off at once, with your own text beside it because it draws none. | `.lumenCheckbox` for one of several options in a form. | Forms & Controls, Settings, Sheets & Settings, Data & Git, Settings Window |
| [`LumenPopUp`](#lumenpopup) | One choice from a list that is too long or too wide to show at once. | `LumenSegmentedControl` for a few short choices; `LumenPullDownButton` for actions. | Wizard Window, Split Workspace Window, Binary Inspector Window |
| [`LumenPopUpLabel`](#lumenpopuplabel) | The pop-up look on a menu you build yourself, when its items are not just a list of values. | `LumenPopUp` for a plain choice from a list. | Menus |
| [`LumenSegmentedControl`](#lumensegmentedcontrol) | Two to four short choices that should all be visible in one row of a form. | `LumenModeSwitcher` for switching what a pane shows; `LumenPopUp` for a longer list. | Forms & Controls, Motion |
| [`LumenRadioGroup`](#lumenradiogroup) | One of a few choices that need full phrases, or a field of their own under one of them. | `LumenSegmentedControl` for short words in a row; `LumenPopUp` for a long list. | Forms & Controls |
| [`LumenRadioButton`](#lumenradiobutton) | Radio buttons you lay out yourself, such as side by side or among other controls. | `LumenRadioGroup` for an ordinary column of them. |  |
| [`LumenCheckboxGrid`](#lumencheckboxgrid) | Many related on or off options that would make too tall a single column. | `.lumenCheckbox` for one or a few. | Forms & Controls |
| [`LumenDependentGroup`](#lumendependentgroup) | Settings that only make sense while another setting is on. |  | Forms & Controls |
| [`LumenInheritedPicker`](#lumeninheritedpicker) | A choice that follows an app-wide default unless the person overrides it for this item. | `LumenPopUp` when there is no default to follow. | Forms & Controls |

## Entry

Ask what the person is putting in: a line of text, a number, a date or time, several items, or a key press. Take the field for that, and an editor when they build a whole list or rule.

See also: [`LumenPopUp`](#lumenpopup), [`LumenSettingsTextRow`](#lumensettingstextrow), [`LumenSettingsNumberRow`](#lumensettingsnumberrow), [`LumenFilterField`](#lumenfilterfield).

| Component | Use it for | Instead | In the Catalog |
|---|---|---|---|
| [`LumenTextField`](#lumentextfield) | One line of free text in an inspector or form that your app lays out itself. | `LumenComboField` to suggest values; `LumenSettingsTextRow` for a named setting. | Settings, Settings Window |
| [`LumenNumberField`](#lumennumberfield) | A number the person knows and wants to type or nudge, kept within limits, with its unit. | `LumenSlider` to set a level by feel; `LumenSettingsNumberRow` for a named setting. | Forms & Controls |
| [`LumenComboField`](#lumencombofield) | Text that is usually one of a few known values but may also be anything the person types. | `LumenPopUp` when only the listed values are allowed. | Forms & Controls |
| [`LumenSlider`](#lumenslider) | A level within a range that people set by dragging, such as volume, opacity or a delay. | `LumenNumberField` when the exact figure is what matters. | Forms & Controls |
| [`LumenDateField`](#lumendatefield) | A calendar day, such as a due date, typed or stepped in place, or picked from a calendar popover. | `LumenTimeField` for the time of day; use both on one `Date` when you need both. | Forms & Controls |
| [`LumenDateRangeField`](#lumendaterangefield) | A span of whole days, such as a trip or a report period, typed or picked from a month. | `LumenDateField` for a single day. | Forms & Controls |
| [`LumenTimeField`](#lumentimefield) | A time of day, such as when a reminder or a nightly backup should run. | `LumenDateField` for the day. | Forms & Controls |
| [`LumenTokenField`](#lumentokenfield) | Several short words on one thing, such as tags or recipients, added and removed as chips. | `LumenListEditor` for longer entries that each need a row of their own. | Forms & Controls |
| [`LumenStepper`](#lumenstepper) | A number changed in small fixed steps with minus and plus, with no typing. | `LumenNumberField` when people may want to type the value. | Forms & Controls |
| [`LumenListEditor`](#lumenlisteditor) | A list of short strings the person adds to and removes from, such as ignored file names. | `LumenTokenField` for a few short tags; `LumenKeyValueEditor` for names with values. | Forms & Controls |
| [`LumenSentenceRow`](#lumensentencerow) | A setting that reads best as a sentence with its controls inside, such as a limit on uploads. | `LumenSettingsRow` for a plain name with one control. | Forms & Controls |
| `LumenSentenceText` | The words between the controls of such a sentence. Part of [`LumenSentenceRow`](#lumensentencerow). |  | Forms & Controls |
| [`LumenKeyValueEditor`](#lumenkeyvalueeditor) | Pairs of names and values that the person makes up, such as environment variables. | `LumenListEditor` for single strings. | Forms & Controls |
| [`LumenShortcutRecorder`](#lumenshortcutrecorder) | Letting people choose their own keyboard shortcut for a command. |  | Search & Navigation |
| [`.lumenExactText`](#lumenexacttext) | Keys, identifiers and hashes that must stay as typed, with no smart quotes or autocorrection. |  |  |
| [`.lumenFieldStyle`](#lumenfieldstyle) | A plain `TextField` of your own, for a bar or a row where `LumenTextField` is too much. It keeps its font's height. | `LumenTextField` for a field in a form, `LumenInlineField` in a `LumenFieldRow`. |  |
| [`LumenRuleEditor`](#lumenruleeditor) | Rules the person builds from conditions, such as a saved search or a mail filter. |  | Forms & Controls |
| [`LumenCompletionList`](#lumencompletionlist) | Suggestions under the cursor while someone types in an editor or command line you built. | `LumenComboField` for a field with a fixed set of suggestions. | Search & Navigation |

## Pickers

Ask what is being picked: any color (color well, or a grid of them), one of the theme's hues (hue swatches in a row, or a hue button that opens them), an icon, or a font.

See also: [`LumenPopUp`](#lumenpopup), [`LumenSwitch`](#lumenswitch), [`LumenThemeGallery`](#lumenthemegallery), [`LumenAppearanceSettings`](#lumenappearancesettings).

| Component | Use it for | Instead | In the Catalog |
|---|---|---|---|
| [`LumenColorWell`](#lumencolorwell) | Letting people choose any color, such as a highlight or background, in the system color panel. | `LumenHueSwatchPicker` for a category color that should follow the theme. | Forms & Controls |
| [`LumenHueSwatchPicker`](#lumenhueswatchpicker) | A color for a folder, tag or label, chosen from the theme's hues shown side by side. | `LumenHuePickerButton` when there is only room for one control. | Split Workspace Window |
| [`LumenHuePickerButton`](#lumenhuepickerbutton) | The same choice of hue in a tight row, such as in an inspector, with the swatches in a popover. | `LumenHueSwatchPicker` when there is room to show them all. | Popovers |
| [`LumenCodeFontPicker`](#lumencodefontpicker) | The Settings control where people choose the monospaced font and size your app shows code in. | `LumenFontPicker` when the style matters too, or for fonts that aren't monospaced. | States & Rows |
| [`LumenFontPicker`](#lumenfontpicker) | Choosing a font by family, style and size, from monospaced families unless you pass others. | `LumenCodeFontPicker` for the code font that Lumen's monospaced text follows. | Forms & Controls |
| [`LumenIconPicker`](#lumeniconpicker) | Letting people give an item, such as a notebook or a project, an icon from a set you offer. |  | Forms & Controls |
| [`LumenColorGrid`](#lumencolorgrid) | Many related colors edited together, named by row and column, such as a color scheme. | `LumenColorWell` for one or two colors. | Forms & Controls |
| [`LumenSwatchStrip`](#lumenswatchstrip) | A small preview of a set of colors, beside the name of a color scheme. It isn't clickable. | `LumenSwatchMenuLabel` for the same preview on a menu item. | Forms & Controls |
| [`LumenSwatchMenuLabel`](#lumenswatchmenulabel) | Menu items that each choose a color scheme and show its colors. | `LumenSwatchStrip` outside a menu. | Forms & Controls |

## Settings

How many categories? Many: the sidebar settings view. A few: a tab view with the settings tab modifier. Inside each, use a pane, native controls, and a settings row where a setting needs more.

See also: [`LumenFormSection`](#lumenformsection), [`LumenSwitch`](#lumenswitch), [`LumenThemeGallery`](#lumenthemegallery), [`LumenBanner`](#lumenbanner), [`LumenEmptyState`](#lumenemptystate).

| Component | Use it for | Instead | In the Catalog |
|---|---|---|---|
| [`LumenSettingsPane`](#lumensettingspane) | One category of a settings window: its icon, title and summary above its settings. | `LumenSettingsHeader` when you lay out the rest of the page yourself. | Settings, Settings Window |
| [`LumenSettingsRow`](#lumensettingsrow) | A setting that needs a line of explanation, with its control at the trailing edge. | `Toggle` or `Picker` alone when the name says enough; `LumenSettingsTextRow` for text. | Settings, Forms & Controls, Sheets & Settings, Settings Window |
| [`LumenSettingsSidebarView`](#lumensettingssidebarview) | A settings window with a sidebar of categories, a search field and Back and Forward. | `.lumenSettingsTab` for a few categories that don't need search. | Settings Window |
| [`.lumenSettingsScene`](#lumensettingsscene) | Giving the `Settings` scene that holds the sidebar view its title bar and window sizing. Part of [`LumenSettingsSidebarView`](#lumensettingssidebarview). |  | Settings Window |
| [`.lumenSettingsTab`](#lumensettingstab) | A settings window with a few categories as tabs, each with a colored icon. | `LumenSettingsSidebarView` for many categories or when people need to search. | Settings |
| [`LumenAppearanceSettings`](#lumenappearancesettings) | A finished Appearance category: row density, following the system accent color and choosing a theme. | `LumenThemeGallery` for the themes alone. | Settings, Settings Window |
| [`LumenSettingsTextRow`](#lumensettingstextrow) | A setting the person types, such as a name, an address or a folder path. | `LumenSettingsNumberRow` for a whole number. | Settings Window |
| [`LumenSettingsNumberRow`](#lumensettingsnumberrow) | A whole number within limits, with its unit, such as a timeout or a size. | `LumenSettingsRow` with a `Slider` or `Picker` when an exact number doesn't matter. | Settings Window |
| [`LumenSettingsButtonRow`](#lumensettingsbuttonrow) | Buttons that act on the settings above them, lined up with the controls in a form. |  | Settings Window |
| [`LumenSettingsStatusRow`](#lumensettingsstatusrow) | Telling how something stands, such as a connection or a last backup, inside a settings form. | `LumenIntegrationRow` when the person can also switch it on or off. | Settings Window |
| [`LumenSettingsEmptyRow`](#lumensettingsemptyrow) | A settings section with nothing to list yet, with an optional button that fixes that. | `LumenEmptyState` when a whole page or pane is empty. | Settings Window |
| [`LumenIntegrationRow`](#lumenintegrationrow) | A helper tool or service the person switches on, showing whether it was found or is running. | `LumenSettingsStatusRow` for a state alone; `LumenManagedToolRow` for a tool your app installs. | Forms & Controls |
| [`LumenSettingsCard`](#lumensettingscard) | A few related rows in one rounded box, with lines between them, outside a grouped form. | `.lumenCard` for other content; `LumenSettingsPane` already draws boxes in its default style. | Forms & Controls, Wizard Window |
| [`LumenSettingsGroup`](#lumensettingsgroup) | Rows and controls that belong together in a rich pane, set apart by space and not by a box. | `LumenSettingsCard` for a visible box; `LumenFormSection` when the group needs a title. | Settings, Settings Window |
| [`LumenSettingsHeader`](#lumensettingsheader) | The icon, title and summary at the top of a settings page that you lay out yourself. | `LumenSettingsPane`, which already has this header. | Sheets & Settings, Settings Window |
| [`.lumenSettingsQuery`](#lumensettingsquery) | Highlighting the settings rows that match a search field you provide yourself. | `LumenSettingsSidebarView` when you use that window; its own search already does this. |  |
| [`.lumenSettingsPreferredSize`](#lumensettingspreferredsize) | Opening the settings window at your own size instead of one fitted to the tallest category. Part of [`LumenSettingsSidebarView`](#lumensettingssidebarview). |  |  |

## Forms and Sheets

A sheet frames a task that has to be finished or canceled. Inside it, group labeled controls in form sections. For the details of one item shown on a card in a window, use a field list.

See also: [`LumenSettingsPane`](#lumensettingspane), [`LumenSettingsRow`](#lumensettingsrow), [`LumenInspector`](#lumeninspector), [`LumenWizardWindow`](#lumenwizardwindow).

| Component | Use it for | Instead | In the Catalog |
|---|---|---|---|
| [`LumenSheet`](#lumensheet) | A short task over a window, such as naming something new, that ends in one action or Cancel. | `LumenWizardWindow` for several steps; `.lumenInputPalette` to ask for one value; a system alert for a plain yes or no. | Sheets & Settings |
| [`LumenFormSection`](#lumenformsection) | A titled group of controls in a sheet or a custom pane. | SwiftUI `Section` inside a grouped `Form`; `LumenFieldList` for one item's details. | Sheets & Settings, Settings, Settings Window |
| `LumenFormRow` | A label in a fixed column with any control beside it, so the controls of a form line up. Part of [`LumenFormSection`](#lumenformsection). | `LumenFieldRow` on a field list, with the value at the trailing edge. | Forms & Controls, Components |
| [`LumenFieldList`](#lumenfieldlist) | The details of one item, such as an account or a server, edited on a titled card. | `LumenFormSection` in a sheet. | Forms & Controls |
| `LumenFieldRow` | One named value on the card: a plain or secure text field, or any control you give it. Part of [`LumenFieldList`](#lumenfieldlist). |  | Forms & Controls |
| [`LumenInlineField`](#lumeninlinefield) | The row's borderless field, written out when you put something else beside it in the row. Part of `LumenFieldRow`. | `LumenTextField` for a bordered field anywhere else. | Forms & Controls |

## Search and Commands

What is the person after? A command by name: the command palette. Text inside files: the find panel with search results. One typed value: an input palette. Keys to learn: the shortcuts sheet.

See also: [`LumenCommandMenu`](#lumencommandmenu), [`LumenFilterField`](#lumenfilterfield), [`.lumenPanelCommands`](#lumenpanelcommands), [`.lumenPaneCommands`](#lumenpanecommands).

| Component | Use it for | Instead | In the Catalog |
|---|---|---|---|
| [`.lumenCommandPalette`](#lumencommandpalette) | Letting people find and run any command by typing its name, in a panel that opens with ⌘K. | `LumenFindPanel` for searching text; `.lumenCommandMenu` for a short list of actions. | Workspace Window |
| [`LumenViewCommands`](#lumenviewcommands) | Menu bar items for the command palette, showing and hiding side panels and switching tabs. | `CommandMenu` for your app's own commands. | Workspace Window |
| [`.lumenMenuOwnsShortcuts`](#lumenmenuownsshortcuts) | A window of an app with these menu items, so its toolbar and palette don't claim their keys. Part of [`LumenViewCommands`](#lumenviewcommands). |  | Workspace Window |
| [`LumenFindPanel`](#lumenfindpanel) | Searching the text of many files from a sidebar, with a choice of where to look and optional replacing. | `LumenFilterField` for filtering one list; `.lumenCommandPalette` for finding commands. | Search & Navigation |
| [`LumenSearchResults`](#lumensearchresults) | Matching lines from many files, grouped by file, where clicking a line opens it. | `LumenHighlightedText` for marking matches in a list of your own. | Search & Navigation |
| [`.lumenShortcutsSheet`](#lumenshortcutssheet) | A searchable list of your app's keyboard shortcuts that people open from the Help menu. | `LumenShortcutsSheet` when you present the list yourself. |  |
| [`LumenShortcutsCommands`](#lumenshortcutscommands) | Adding Help › Keyboard Shortcuts to the menu bar, which opens the focused window's list. Part of [`.lumenShortcutsSheet`](#lumenshortcutssheet). |  |  |
| [`LumenKeycap`](#lumenkeycap) | Showing a key combination in your own panel or help text; native menus draw their own. |  | Components, Settings, Settings Window |
| [`LumenHighlightedText`](#lumenhighlightedtext) | Marking the matching part of each name in a list that you filter yourself. | `LumenSearchResults` for matching lines grouped by file. | Search & Navigation |
| [`.lumenGoToLine`](#lumengotoline) | Jumping to a line, or a line and column, that the person types into a floating field. | `.lumenInputPalette` for any other single value. |  |
| [`.lumenInputPalette`](#lumeninputpalette) | Asking for one value, such as a page number or a name, in a floating field instead of a sheet. | `.lumenGoToLine` for line numbers; `LumenSheet` when there is more than one value. |  |
| [`LumenShortcutsSheet`](#lumenshortcutssheet) | The searchable shortcut list in a sheet or utility window that you open yourself. | `.lumenShortcutsSheet` to open it from the Help menu. |  |
| [`.lumenShortcutsPreferredSize`](#lumenshortcutspreferredsize) | Opening the shortcut list at your own width and height; long lists scroll. Part of [`LumenShortcutsSheet`](#lumenshortcutssheet). |  |  |
| [`LumenCommandPalette`](#lumencommandpalette) | The command palette placed inside a window or panel of your own, not floating over one. | `.lumenCommandPalette` for the usual palette over a window. |  |
| [`.lumenCommandPaletteSize`](#lumencommandpalettesize) | A wider or taller palette, for long command names or many results. Part of [`.lumenCommandPalette`](#lumencommandpalette). |  |  |
| [`LumenInputPalette`](#lumeninputpalette) | A large field that asks for one value, placed inside a window or panel of your own. | `.lumenInputPalette` to float it over a window. | Search & Navigation |
| [`.lumenInputPaletteSize`](#lumeninputpalettesize) | A wider or taller input palette, for long values or help text. Part of [`.lumenInputPalette`](#lumeninputpalette). |  |  |

## Menus and Popovers

A list of actions? Keep a native menu and add menu labels; use a command menu only for subtitles or keycaps in a popover. Text or controls: the popover modifier, or its content view for buttons.

See also: [`.lumenCommandPalette`](#lumencommandpalette), [`.lumenLaunchMenu`](#lumenlaunchmenu), [`LumenPullDownButton`](#lumenpulldownbutton), [`LumenInfoButton`](#lumeninfobutton).

| Component | Use it for | Instead | In the Catalog |
|---|---|---|---|
| [`LumenMenuLabel`](#lumenmenulabel) | A colored icon on a native menu item; macOS decides whether to show it, and macOS 27 usually hides it. | `.lumenCommandMenu` when items need a subtitle and icons that always show. | Menus |
| [`.lumenPopover`](#lumenpopover) | A short explanation or a few details under a titled header, opened from a button. | `LumenPopoverContent` when it ends in buttons; `LumenInfoButton` for one message behind an icon. | Popovers |
| [`LumenPopoverContent`](#lumenpopovercontent) | A popover that ends in buttons such as Cancel and Export, shown with your own `.popover`. | `.lumenPopover` when it needs no buttons at the bottom. | Popovers |
| [`.lumenCommandMenu`](#lumencommandmenu) | Quick actions from a button that need subtitles, colored icons or visible key combinations. | `Menu` for ordinary actions; `.lumenCommandPalette` when people search by name. | Menus |
| [`LumenCommandMenu`](#lumencommandmenu) | A list of actions with subtitles or keycaps in a panel or overlay that you present yourself. | `.lumenCommandMenu` to open it in a popover from a button. | Menus |
| [`.lumenCommandMenuMaximumHeight`](#lumencommandmenumaximumheight) | A long command menu that should start scrolling at a height you choose. Part of [`.lumenCommandMenu`](#lumencommandmenu). |  |  |

## Text and Labels

For a small label ask what it says: a state (badge), how many (count), which category (tag), a name with its value (pill) or what kind of thing (symbol badge). Long text: read or edit?

See also: [`LumenStatusLabel`](#lumenstatuslabel), [`LumenKeycap`](#lumenkeycap), [`LumenHighlightedText`](#lumenhighlightedtext), [`LumenCodeListing`](#lumencodelisting).

| Component | Use it for | Instead | In the Catalog |
|---|---|---|---|
| [`LumenBadge`](#lumenbadge) | A short fact about something, such as Draft or Signed, colored by what it means. | `LumenStatusLabel` for a state such as Running; `LumenTag` for a category. | Components, Glyphs, Settings Window |
| [`LumenCount`](#lumencount) | How many things a row or section holds, at its trailing edge. | `LumenBadge` when the number needs a word or a warning color. | States & Rows |
| [`LumenTag`](#lumentag) | Which category something belongs to, shown as a colored dot and its name. | `LumenBadge` for a state such as a warning or success. | Components |
| [`LumenPill`](#lumenpill) | A small fact that needs its name, such as a version number or a total of songs. | `LumenBadge` for a single word; `LumenPropertyRow` for a line in an inspector. | Components, Glyphs |
| [`LumenSymbolBadge`](#lumensymbolbadge) | A tiny colored icon that says what kind of thing a row is, such as a file type. | `LumenBadge` when the kind should be spelled out. | Components |
| [`LumenSelectableText`](#lumenselectabletext) | Long read-only text, such as a report or transcript, that people select, copy and search. | SwiftUI `Text` for short text; `LumenRichTextView` when people edit it. | States & Rows |
| [`LumenRichTextView`](#lumenrichtextview) | Text the person writes with bold, italic, underline and lists, such as a note. | `LumenSelectableText` to show text that can't be edited. | Forms & Controls |
| [`.lumenTagTint`](#lumentagtint) | Tinting a whole row in the color the person tagged it with. | `LumenTag` to name the category in words. |  |
| [`.lumenNumericText`](#lumennumerictext) | A number that changes on screen and should roll to its new value instead of jumping. |  | Motion |

## Icons

Is it a mark in text or a button, or a colored square that identifies something? Use a symbol for the first and an icon tile for the second. A glyph view draws one glyph at a size you set.

See also: [`LumenSymbolBadge`](#lumensymbolbadge), [`LumenToolbarIcon`](#lumentoolbaricon), [`LumenAppIcon`](#lumenappicon).

| Component | Use it for | Instead | In the Catalog |
|---|---|---|---|
| [`LumenSymbol`](#lumensymbol) | An icon by name, either a system symbol or one of Lumen's own, at the size of the text. | `LumenIconTile` for a colored square icon. | Glyphs, Motion, Menu Bar Panel |
| [`LumenIconTile`](#lumenicontile) | A solid colored square icon for a section or for an item that has no picture of its own. | `LumenSymbol` for a mark in text; `LumenSymbolBadge` for a tiny tinted one in a row. | Icon Tiles, Glyphs, Popovers, Split Workspace Window, Binary Inspector Window |
| [`.lumenIconRole`](#lumeniconrole) | A tile that heads a section or is a whole button, so that layout tests expect it larger. Part of [`LumenIconTile`](#lumenicontile). |  |  |
| [`LumenGlyphView`](#lumenglyphview) | One of Lumen's drawn glyphs, or one your app drew in code, at an exact size. | `LumenSymbol` when you have a name and want it to match the text. |  |
| [`.lumenIconOnlyControl`](#lumenicononlycontrol) | Your own icon-only button, so that layout tests fail when its click area is too small. | `.lumenToolbarIcon` or `.lumenPanelIcon`, which already include this check. | Split Workspace Window |

## Charts

Ask what you have: amounts per category (bars), amounts in an order where the change matters (lines) or raw measurements whose spread matters (histogram). For more, style Swift Charts.

See also: [`LumenStatsCard`](#lumenstatscard), [`LumenProgressBar`](#lumenprogressbar).

| Component | Use it for | Instead | In the Catalog |
|---|---|---|---|
| [`LumenBarChart`](#lumenbarchart) | Comparing amounts across a few named categories, such as orders per weekday. | `LumenHistogram` for raw measurements; `LumenLineChart` to show a trend. | Data & Git |
| [`LumenLineChart`](#lumenlinechart) | How an amount changes over evenly spaced, named steps such as months. | `LumenBarChart` to compare unrelated categories; Swift Charts for real dates on the axis. | Data & Git |
| [`LumenHistogram`](#lumenhistogram) | Seeing how raw measurements, such as song lengths, spread when you haven't counted them. | `LumenBarChart` when you already have a count for each group. | Data & Git |
| [`.lumenChartStyle`](#lumenchartstyle) | A chart you draw with Swift Charts that should have the theme's colors, grid and fonts. | `LumenBarChart`, `LumenLineChart` or `LumenHistogram` when one of them fits. |  |

## Code and Logs

Is it code to read, lines the app logged, or part of a disassembly? Use a listing or sample, the log console, or the listing-row, string and graph pieces. Syntax colors need the theme registry to include the code pack: `LumenRegistry(packs: [.core, .code])`.

See also: [`LumenConsole`](#lumenconsole), [`LumenHexDump`](#lumenhexdump), [`LumenCodeFontPicker`](#lumencodefontpicker).

| Component | Use it for | Instead | In the Catalog |
|---|---|---|---|
| [`LumenCodeListing`](#lumencodelisting) | Read-only source code with line numbers and one line marked, such as an excerpt around an error. | `LumenCodeSample` for commands; a text view with `LumenLineNumberRuler` for long files. | Editor, Binary Inspector Window |
| [`LumenLogConsole`](#lumenlogconsole) | Timestamped messages from your app or its plug-ins that people filter, search and copy. | `LumenConsole` for a debugger transcript where people type commands. | Workspace Window |
| [`LumenLogFilterBar`](#lumenlogfilterbar) | Source, search, level and Clear controls over your own log view, which does the filtering. | `LumenLogConsole` when a table of time, source and message will do; it includes this bar. | Workspace Window |
| [`LumenCodeSample`](#lumencodesample) | Commands that people read or copy, in help text or a settings pane. | `LumenCodeListing` for source code with line numbers and syntax colors. | Forms & Controls |
| [`.lumenCodeFont`](#lumencodefont) | Making the code, logs and other monospaced text Lumen draws use the font a person chose. | `LumenCodeFontPicker` for the control where they choose it. | States & Rows, Binary Inspector Window |
| [`LumenMinimap`](#lumenminimap) | A long document in miniature beside it, to see which part is visible and click or drag to move. |  | Data & Git |
| [`.lumenListingRow`](#lumenlistingrow) | Rows of a disassembly you lay out, marked as selected, stopped at, patched or tagged. | `LumenCodeListing` for plain source; `.lumenRowBackground` for rows of an ordinary list. | Editor, Workspace Window, Binary Inspector Window |
| `LumenProgramCounterMarker` | The arrow in the gutter that shows which instruction the debugger is stopped at. Part of [`.lumenListingRow`](#lumenlistingrow). |  | Editor |
| [`LumenBranchLanes`](#lumenbranchlanes) | Arrows beside a disassembly that show where each jump goes. Part of [`.lumenListingRow`](#lumenlistingrow). |  | Editor, Binary Inspector Window |
| [`LumenStringLiteral`](#lumenstringliteral) | A quoted string in code, with its escapes and format specifiers in their own colors. | `LumenStringRow` for a list of strings with their addresses. | Components |
| [`LumenStringRow`](#lumenstringrow) | A list of the strings found in a program, each with its address and section. | `LumenStringLiteral` for a string inside a line of code. | Editor, Binary Inspector Window |
| [`LumenGraphNode`](#lumengraphnode) | One block of a control-flow graph; you place the blocks and draw the lines between them. |  | Editor, Binary Inspector Window |
| [`LumenGraphEdgeBadge`](#lumengraphedgebadge) | The T or F on a line between two blocks, to show which way a branch goes. Part of [`LumenGraphNode`](#lumengraphnode). |  | Editor, Binary Inspector Window |

## Debugging

What is the person looking at in the stopped program? Use the call stack list, the variable tree, the watch list, the breakpoint row, the register grid or the hex dump. For commands, use the console when people type anything, or the command field for one action with fixed inputs.

See also: [`LumenLogConsole`](#lumenlogconsole), [`.lumenListingRow`](#lumenlistingrow), `LumenProgramCounterMarker`.

| Component | Use it for | Instead | In the Catalog |
|---|---|---|---|
| [`LumenStackFrameList`](#lumenstackframelist) | The calls that led to where the program stopped, so people can pick a frame to inspect. |  | Debugger |
| [`LumenVariableTree`](#lumenvariabletree) | The variables of the selected frame, in groups, with values that open to show their members. | `LumenWatchList` for expressions people type; `LumenRegisterGrid` for CPU registers. | Debugger |
| [`LumenVariableRow`](#lumenvariablerow) | One variable in a list you lay out yourself. | `LumenVariableTree` for groups of variables with their types lined up. | Debugger |
| [`LumenConsole`](#lumenconsole) | A debugger's transcript, with a line at the bottom for typing commands, or read-only without one. | `LumenLogConsole` for log messages to filter; `LumenCommandField` for one fixed action. | Debugger |
| [`LumenBreakpointRow`](#lumenbreakpointrow) | A list of saved breakpoints that people turn on and off, edit and delete. | `LumenBreakpointMarker` for only the on/off arrow, in a row of your own. | Debugger |
| [`LumenBreakpointMarker`](#lumenbreakpointmarker) | Turning one breakpoint on or off from a gutter or a row you lay out. | `LumenBreakpointRow` for a list of breakpoints with their state and hit counts. | Components, Debugger |
| [`LumenWatchList`](#lumenwatchlist) | Expressions people add and keep, with an Evaluate button for their values at this stop. | `LumenVariableTree` for the variables the frame already has. | Debugger |
| [`LumenCommandField`](#lumencommandfield) | One debugger action with fixed inputs, such as evaluating an expression or writing memory. | `LumenConsole` when people may type any command. | Debugger |
| `LumenEvaluationResult` | The value and type an expression came to, or why it failed, under the field that ran it. Part of [`LumenCommandField`](#lumencommandfield). |  | Debugger |
| [`LumenRegisterGrid`](#lumenregistergrid) | CPU registers, with the ones that changed since the last stop marked. | `LumenVariableTree` for named variables in the source. | Debugger |
| [`LumenHexDump`](#lumenhexdump) | Raw memory or file bytes with addresses and ASCII, where people select a range. |  | Debugger, Binary Inspector Window |

## Comparing Versions

Are people reading two versions, looking back through history, or saving a new one? Use the comparison header and change stepper around your own diff, the history row, or the commit composer. The ref pill and avatar show a branch or a person outside a history row.

See also: [`LumenChecklistTree`](#lumenchecklisttree), [`LumenMinimap`](#lumenminimap).

| Component | Use it for | Instead | In the Catalog |
|---|---|---|---|
| [`LumenComparisonHeader`](#lumencomparisonheader) | Naming the two versions above a side-by-side comparison, with a menu to pick another one. |  | Data & Git |
| [`LumenDiffNavigator`](#lumendiffnavigator) | Going from one change to the next in a comparison, and ignoring whitespace differences. |  | Data & Git |
| [`LumenHistoryRow`](#lumenhistoryrow) | Showing a history of commits, each with its message, hash, branches, time and author. |  | Data & Git |
| [`LumenCommitComposer`](#lumencommitcomposer) | Writing a commit message, choosing to amend, and committing with a button or Command-Return. |  | Data & Git |
| [`LumenRefPill`](#lumenrefpill) | A branch, tag or HEAD named outside a history row, such as in a header or inspector. | `LumenHistoryRow` for the refs of a commit in a list; it draws the pills itself. | Data & Git |
| [`LumenAvatar`](#lumenavatar) | Showing who wrote something when you have only their name, with the same color every time. |  | Data & Git |

## Themes

First give each window a root: the palette root if your app has themes, the plain root if it only needs an accent and light or dark. Then ask what should differ: color, size or row spacing, or whether people pick a theme themselves (the gallery and the editor).

See also: [`LumenAppearanceSettings`](#lumenappearancesettings), [`.lumenRaisedGround`](#lumenraisedground).

| Component | Use it for | Instead | In the Catalog |
|---|---|---|---|
| [`.lumenPaletteRoot`](#lumenpaletteroot) | The root of every window in an app with themes, so that all views in it use the theme's colors. | `.lumenRoot` when you only want an accent color and light or dark. | Themes, Workspace Window, Settings Window, Welcome Window |
| [`.lumen`](#lumen) | Coloring your own text and backgrounds with the theme's colors, named by what they are for. | `@Environment(\.lumenPalette)` under a root tint, a surface or a theme store of the window's own. | Browse, Data & Git, Conformance |
| [`.lumenRoot`](#lumenroot) | A small app that wants Lumen's components in its own accent color, without a theme store. | `.lumenPaletteRoot` when the app has a theme store or lets people choose themes. |  |
| [`LumenThemeGallery`](#lumenthemegallery) | A settings page where people choose, import and customize themes. | `LumenAppearanceSettings` for a whole appearance page; `LumenThemeCard` for your own grid. | Themes |
| [`.lumenDensityRoot`](#lumendensityroot) | Rows that follow the compact, regular or comfortable spacing the person chose in settings. | `.lumenEnvironmentDensityRoot` for a window with a theme store of its own. | Workspace Window, Settings Window |
| [`.lumenTextScale`](#lumentextscale) | A text size setting in your app, from 0.9 to 1.3, that resizes Lumen's components in a window. | `.lumenMetrics` when you set the fonts and sizes yourself; it overrides this. | Workspace Window, Settings Window |
| [`.lumenMetrics`](#lumenmetrics) | Your app's own corner radii, spacing, row heights or fonts in place of Lumen's. | `.lumenTextScale` when only the size should change with a setting. | Motion |
| [`.lumenSurface`](#lumensurface) | A code editor or document canvas that people can give a different theme from the window. | `.lumenPaletteRoot` for a whole window. |  |
| [`.lumenEnvironmentDensityRoot`](#lumenenvironmentdensityroot) | The row spacing choice in a window that has its own theme store. | `.lumenDensityRoot` for windows that use the app's shared store. |  |
| [`LumenThemeEditor`](#lumenthemeeditor) | Letting people change a theme's colors and save the result as a theme of their own. | `LumenThemeGallery` for choosing a theme; it already opens this editor. | Themes |
| [`.lumenThemeEditorInspectorWidth`](#lumenthemeeditorinspectorwidth) | Another width for the editor's column of findings, when the automatic one doesn't suit. Part of [`LumenThemeEditor`](#lumenthemeeditor). |  |  |
| [`LumenThemeCard`](#lumenthemecard) | A theme picker that you lay out yourself, with one selectable card for each theme. | `LumenThemeGallery` for a complete picker with import and customizing. | Themes |
| [`LumenThemeMiniature`](#lumenthememiniature) | A small picture of what a theme looks like, inside a menu, list or card of your own. | `LumenThemeCard` when people click it to choose the theme. | Themes |
| [`LumenShowcase`](#lumenshowcase) | Checking how your theme and metrics look on a sample window while you design them. | `LumenThemeMiniature` for a small picture of one theme. | Overview, Themes |

## Depth and Motion

Ask what the view should seem to do. Group content on the page: a card. Float over the window: elevation. Draw the eye to one mark: glow. Change or appear: animation and transition. The other members are finishing touches: a window tint, backlit icon tiles and raised colors in dark mode.

See also: [`LumenIconTile`](#lumenicontile), [`LumenModeSwitcher`](#lumenmodeswitcher), [`LumenSidebarSwitcher`](#lumensidebarswitcher).

| Component | Use it for | Instead | In the Catalog |
|---|---|---|---|
| [`.lumenCard`](#lumencard) | Setting related content apart from the page in a filled box with a thin border. | `.lumenElevation` for something that floats; `LumenSettingsCard` for rows with lines between. | States & Rows, Debugger, Editor, Conformance |
| [`.lumenAnimation`](#lumenanimation) | Animating what changes when a value changes, with the timing Lumen uses for that kind of thing. | `LumenMotion` when an action such as scrolling must run inside an animation. | Motion |
| [`.lumenTransition`](#lumentransition) | How a panel, notice or detail enters and leaves when it is added to or removed from a view. | `.lumenAnimation` for a view that stays and only changes; a transition needs it too. | Motion |
| [`.lumenElevation`](#lumenelevation) | A shadow under a menu or popover that you draw yourself, so it floats over the window. | `.lumenCard` for content that is part of the page. | States & Rows |
| [`.lumenRaisedGround`](#lumenraisedground) | A card or popover you draw yourself, so that progress tracks and inset fields show up in dark mode. | `.lumenCard` when a plain card will do; it already does this. |  |
| [`.lumenAmbientWash`](#lumenambientwash) | A faint tint of the accent color across a whole window that you build yourself. |  | Binary Inspector Window |
| [`.lumenGlow`](#lumenglow) | A soft colored light behind one important mark, such as a large icon or a selected node. | `.lumenElevation` for the shadow of a floating surface. | Welcome Window, Editor |
| [`.lumenTileBacklight`](#lumentilebacklight) | A row of icon tiles of your own that casts each tile's color softly onto the surface below. | `LumenModeSwitcher` when the tiles switch modes; it is backlit already. |  |
| [`.lumenBacklightContainer`](#lumenbacklightcontainer) | A backlit strip of your own, so that Lumen's layout checks fail if the light spills past its edge. |  |  |
| [`.lumenBacklightExtent`](#lumenbacklightextent) | A glow shape you draw yourself, so that layout checks can see how far its light reaches. Part of [`.lumenBacklightContainer`](#lumenbacklightcontainer). |  |  |

## Layout Rules

Ask what must not happen to the text. To let it take more lines, use the wrapping modifier. To have layout checks watch a label, column or box, or skip fixed-size text, use those that only report. Use the offscreen modifier when you draw views into images yourself.

| Component | Use it for | Instead | In the Catalog |
|---|---|---|---|
| [`.lumenWrapsWithoutTruncating`](#lumenwrapswithouttruncating) | A sentence or message that should take as many lines as it needs, also in a narrow split view. | `.lumenNeverTruncates` for a label that has to stay on one line. | Menus, Data & Git, Scale, Wizard Window |
| [`.lumenNeverTruncates`](#lumennevertruncates) | A one-line title or button label that must never be cut off, so that Lumen's layout checks report it. | `.lumenWrapsWithoutTruncating` to keep text from being cut off; this one only reports it. | Menu Bar Panel, Binary Inspector Window |
| [`.lumenFixedContainer`](#lumenfixedcontainer) | A card or tile with a fixed height, so that layout checks report content that doesn't fit. | `.lumenNeverTruncates` for one label; `.lumenColumnContent` for width. Not for scroll views. |  |
| [`.lumenReportsVisibleText`](#lumenreportsvisibletext) | A column of shortened names, so that layout checks report two different names that look the same. | `.lumenNeverTruncates` for a label that must not be shortened at all. |  |
| [`.lumenFixedTextSize`](#lumenfixedtextsize) | Text that stays one size at every text size on purpose, so that the text size check skips it. |  |  |
| [`.lumenRendersOffscreen`](#lumenrendersoffscreen) | Your own image tests with `ImageRenderer`, which can't draw scroll views, fields or menus. | `LumenSnapshot` in `LumenConformance` when Lumen renders the image for you; it already sets this. |  |

## Code

Each example compiles as the properties and the body of a view.

### `LumenUtilityWindow`

```swift
@State private var panels = LumenUtilityPanels(sidebar: true, inspector: true)

LumenUtilityWindow(panels: $panels) {
    FileList()
} sidebar: {
    FolderList()
} inspector: {
    FileInfo()
} statusBar: {
    Text("42 files")
} topLeading: {
    Text("Downloads")
}
```

### `.lumenUtilityScene`

```swift
Window("File Checker", id: "checker") {
    UtilityScreen().lumenPaletteRoot()
}
.lumenUtilityScene()
```

### `LumenWorkspaceWindow`

```swift
@State private var panels = LumenWorkspacePanels(leading: true, bottom: true, trailing: true)

LumenWorkspaceWindow(panels: $panels) {
    EditorArea()
} sidebar: {
    FolderList()
} inspector: {
    FileInfo()
} bottom: {
    ConsoleOutput()
} topLeading: {
    Text("Website")
}
```

### `.lumenWorkspaceScene`

```swift
Window("Project", id: "project") {
    WorkspaceScreen().lumenPaletteRoot()
}
.lumenWorkspaceScene()
```

### `LumenDocumentWindow`

```swift
@State private var title = "Trip Notes"
@State private var text = "Pack the camera."

LumenDocumentWindow(title: $title, isModified: true) {
    TextEditor(text: $text)
} statusBar: {
    Text("3 words")
}
```

### `.lumenDocumentScene`

```swift
DocumentGroup(newDocument: NoteFile()) { file in
    NoteScreen(text: file.$document.text).lumenPaletteRoot()
}
.lumenDocumentScene()
```

### `LumenLibraryWindow`

```swift
@State private var panels = LumenLibraryPanels(sourceList: true, detail: true)

LumenLibraryWindow(panels: $panels) {
    PhotoGrid()
} sourceList: {
    AlbumList()
} detail: {
    PhotoDetails()
} statusBar: {
    Text("128 photos")
} topLeading: {
    Text("Photos")
}
```

### `.lumenLibraryScene`

```swift
Window("Library", id: "library") {
    LibraryScreen().lumenPaletteRoot()
}
.lumenLibraryScene()
```

### `LumenMenuBarPanel`

```swift
// Place this in a MenuBarExtra that uses .menuBarExtraStyle(.window).
LumenMenuBarPanel("Backup") {
    Text("Last backup finished at 9:41.")
    Button("Back Up Now") { startBackup() }
        .buttonStyle(.lumenPrimary)
}
```

### `LumenWizardWindow`

```swift
private let pages = [
    LumenWizardPage(id: "folder", title: "Choose a Folder"),
    LumenWizardPage(id: "review", title: "Review"),
]
@State private var current = 0

LumenWizardWindow(pages: pages, current: $current,
                  onCancel: { closeSetup() }, onFinish: { finishSetup() }) { page in
    Text(page.id == "folder" ? "Pick where your music lives." : "Ready to import.")
}
```

### `.lumenWizardScene`

```swift
Window("Set Up", id: "setup") {
    SetupScreen().lumenPaletteRoot()
}
.lumenWizardScene()
```

### `LumenWizardSummary`

```swift
LumenWizardSummary([
    (label: "Folder", value: "~/Music"),
    (label: "Songs", value: "1,204"),
])
```

### `.lumenWizardPreferredSize`

```swift
SetupScreen()
    .lumenWizardPreferredSize(CGSize(width: 800, height: 560))
```

### `.lumenWindowChrome`

```swift
// It glows while the window is active only in the `.drawn` chrome style.
EditorArea()
    .lumenWindowChrome()
```

### `LumenTitlebarBackground`

```swift
Text("Inbox")
    .frame(maxWidth: .infinity, minHeight: 44)
    .background(LumenTitlebarBackground())
```

### `LumenWindowDragArea`

```swift
Text("Inbox")
    .frame(maxWidth: .infinity, minHeight: 44)
    .background(LumenWindowDragArea())
```

### `.lumenPreservesExpandedToolbar`

```swift
EditorArea()
    .lumenPaletteRoot()
    .lumenPreservesExpandedToolbar(true)
```

### `.lumenKeepsWindowFrame`

```swift
EditorArea()
    .lumenPaletteRoot()
    .lumenKeepsWindowFrame()
```

### `LumenWelcomeView`

```swift
@AppStorage("showWelcome") private var showAtLaunch = true
private let recents = [
    LumenRecentItem(title: "Field Notes", detail: "~/Documents/Field Notes"),
]

// Place this in a Window with .windowStyle(.hiddenTitleBar).
LumenWelcomeView(
    appName: "Notebook", tagline: "Notes in order.", markSymbol: "book.closed.fill",
    actions: [
        LumenWelcomeAction("New Notebook", systemImage: "plus", hue: .hueOrange,
                           isPrimary: true) { newNotebook() },
        LumenWelcomeAction("Open…", systemImage: "folder.fill", hue: .hueBlue) {
            openFile()
        },
    ],
    recents: recents, showAtLaunch: $showAtLaunch,
    onOpenRecent: { item in openRecent(item.detail) })
```

### `LumenWelcomePanel`

```swift
LumenWelcomePanel(
    appName: "Notebook", tagline: "Open a notebook to start.",
    markSymbol: "book.closed.fill",
    actions: [
        LumenWelcomeAction("Open…", systemImage: "folder.fill", hue: .hueBlue) {
            openFile()
        },
    ])
```

### `.lumenWelcomeMinimumSize`

```swift
WelcomeScreen()
    .lumenWelcomeMinimumSize(CGSize(width: 600, height: 400))
```

### `.lumenWelcomeRecentColumnWidth`

```swift
WelcomeScreen()
    .lumenWelcomeRecentColumnWidth(360)
```

### `LumenAboutCommands`

```swift
// Pass your own, or the panel names Lumen's author. The link's label doesn't change.
LumenAboutCommands(copyrightHolder: "Your Name",
                   profileURL: URL(string: "https://example.com")!,
                   credits: "Icons by the design team.")
```

### `LumenStarfield`

```swift
ZStack {
    LumenStarfield(seed: 7)
    Text("Season Two").font(.largeTitle)
}
.frame(height: 240)
```

### `LumenAppIcon`

```swift
LumenAppIcon("book.closed.fill", hue: .hueOrange, size: 128)
```

### `LumenWizardStep`

```swift
@State private var selection: String?

LumenWizardStep("Add an Account", choices: [
    LumenWizardChoice(id: "mail", title: "Email", systemImage: "envelope.fill",
                      hue: .hueBlue),
    LumenWizardChoice(id: "cal", title: "Calendar", systemImage: "calendar",
                      hue: .hueRed),
], selection: $selection, step: 1, of: 2,
   onCancel: { closeSheet() }, onNext: { showNextStep() })
```

### `LumenPermissionsGrid`

```swift
@State private var mode = 0o644

LumenPermissionsGrid(mode: $mode)
```

### `LumenManagedToolRow`

```swift
@State private var state = LumenToolInstallState.available

LumenManagedToolRow("Spelling Pack", version: "2.1",
                    detail: "Checks spelling in more languages.",
                    state: state, onInstall: { state = .installing }) {
    Button("Copy Link") { copyLink() }
}
```

### `LumenDropZone`

```swift
@State private var isTargeted = false

LumenDropZone("Drop photos here", isTargeted: isTargeted)
    .dropDestination(for: URL.self) { urls, _ in
        importPhotos(urls)
        return true
    } isTargeted: { isTargeted = $0 }
```

### `.lumenBottomPanel`

```swift
@State private var showsLog = true

EditorArea()
    .toolbar { LumenPanelToggle(edge: .bottom, isOn: $showsLog) }
    .lumenBottomPanel(isPresented: $showsLog) { LogView() }
```

### `.lumenSidebarColumn`

```swift
HSplitView {
    FolderList()
        .lumenSidebarColumn()
    EditorArea()
}
```

### `.lumenColumn`

```swift
HSplitView {
    FileList()
        .lumenColumn(min: 200, ideal: 260, max: 360)
    EditorArea()
        .lumenColumn(min: 320)
}
```

### `LumenProportionalSplit`

```swift
@AppStorage("previewRatio") private var ratio = 0.6

LumenProportionalSplit(ratio: $ratio, minimumFirst: 160, minimumSecond: 100) {
    EditorArea()
} second: {
    PreviewArea()
}
```

### `LumenSplitEditor`

```swift
@State private var layout = LumenEditorLayout(panes: [
    LumenEditorPane(tabs: [
        LumenDocumentTab(id: "note-1", title: "Ideas", systemImage: "doc.text"),
    ]),
])

LumenSplitEditor(layout: $layout) { pane in
    Text(pane.tabs.first { $0.id == pane.selection }?.title ?? "Nothing open")
}
```

### `LumenStackedSidebar`

```swift
@State private var collapsed: Set<String> = []

LumenStackedSidebar([
    LumenStackedPane(id: "lists", title: "Playlists", systemImage: "music.note.list") {
        PlaylistList()
    },
    LumenStackedPane(id: "queue", title: "Up Next", systemImage: "forward.fill",
                     count: 0, emptyMessage: "Nothing queued") {
        QueueList()
    },
], collapsed: $collapsed)
```

### `LumenPanelBar`

```swift
LumenPanelBar("Import", systemImage: "square.and.arrow.down", status: "3 files waiting",
              secondary: [LumenBarAction("Clear") { clearQueue() }],
              primary: LumenBarAction("Start") { startImport() })
```

### `LumenPanelDeckControls`

```swift
private let decks = [
    LumenPanelDeck(id: "log", title: "Activity", systemImage: "text.alignleft"),
    LumenPanelDeck(id: "errors", title: "Problems", systemImage: "exclamationmark.triangle"),
]
@State private var selection = "log"
@State private var isPresented = false

LumenPanelDeckControls(decks: decks, selection: $selection, isPresented: $isPresented)
```

### `.lumenPanelCommands`

```swift
@State private var showsSidebar = true
@State private var showsInspector = false

// The app's scene also needs .commands { LumenViewCommands() }.
EditorArea()
    .lumenPanelCommands(leading: $showsSidebar, trailing: $showsInspector)
    .lumenMenuOwnsShortcuts()
```

### `.lumenPaneCommands`

```swift
private let panes = [
    LumenSidebarItem(id: "files", title: "Folders", systemImage: "folder"),
    LumenSidebarItem(id: "find", title: "Search", systemImage: "magnifyingglass"),
]
@State private var pane = "files"

// The app's scene also needs .commands { LumenViewCommands() }.
EditorArea()
    .lumenPaneCommands(panes, selection: $pane)
```

### `.lumenColumnContent`

```swift
FileList()
    .lumenColumnContent("File list")
    .frame(minWidth: 220, maxWidth: 360)
```

### `LumenDocumentTabBar`

```swift
@State private var selection: String? = "doc-1"
@State private var tabs = [
    LumenDocumentTab(id: "doc-1", title: "Itinerary.md", systemImage: "doc.text"),
    LumenDocumentTab(id: "doc-2", title: "Budget.csv", systemImage: "tablecells",
                     isEdited: true),
]

LumenDocumentTabBar(tabs, selection: $selection) { tab in
    tabs.removeAll { $0.id == tab.id }
    if selection == tab.id { selection = tabs.first?.id }
}
```

### `LumenModeSwitcher`

```swift
@State private var mode = "List"

LumenModeSwitcher(selection: $mode, options: ["List", "Grid", "Map"], style: .pill,
                  title: { $0 })
```

### `.lumenModeSwitcherPlacement`

```swift
@State private var mode = "Edit"

LumenModeSwitcher(selection: $mode, options: ["Edit", "Preview"], title: { $0 })
    .lumenModeSwitcherPlacement(.content)
```

### `LumenContentTabBar`

```swift
@State private var mode = "Write"

LumenContentTabBar {
    LumenModeSwitcher(selection: $mode, options: ["Write", "Preview"],
                      style: .underline, title: { $0 })
} trailing: {
    Button("Share") { shareNote() }
}
```

### `LumenPanelTabs`

```swift
@State private var selection = "info"

LumenPanelTabs(selection: $selection, tabs: [
    LumenPanelTab(id: "info", title: "Details", systemImage: "info.circle"),
    LumenPanelTab(id: "history", title: "History", systemImage: "clock"),
])
```

### `LumenTabbedBox`

```swift
@State private var selection = "Display"

LumenTabbedBox(selection: $selection, tabs: ["Display", "Editing"], title: { $0 }) { tab in
    if tab == "Display" {
        Text("Choose how notes look.")
    } else {
        Text("Choose how typing behaves.")
    }
}
```

### `LumenTabOverview`

```swift
@State private var selection = "tab-1"

LumenTabOverview([
    LumenOverviewTab(id: "tab-1", title: "Harbor.jpg", systemImage: "photo") {
        Color.blue
    },
    LumenOverviewTab(id: "tab-2", title: "Forest.jpg", systemImage: "photo") {
        Color.green
    },
], selection: selection) { selection = $0 }
```

### `.lumenTopBar`

```swift
// The window's scene needs .lumenWorkspaceScene(), or the same window and toolbar styles.
LibraryContent()
    .lumenTopBar {
        LumenTopBar {
            LumenToolbarIdentity("Travel Photos", systemImage: "photo.on.rectangle")
        } trailing: {
            LumenNewItemButton("New Album") { createAlbum() }
        }
    }
```

### `.lumenTopBarPlacement`

```swift
LibraryContent()
    .lumenTopBar {
        LumenTopBar {
            LumenToolbarIdentity("Order Desk", systemImage: "shippingbox.fill")
        } trailing: {
            LumenNewItemButton("New Order") { createOrder() }
        }
    }
    .lumenTopBarPlacement(.underTitleBar)
```

### `LumenToolbarIdentity`

```swift
LumenToolbarIdentity("Field Notes", subtitle: "~/Documents/Notes",
                     systemImage: "book.closed.fill", hue: .hueTeal)
```

### `LumenStatusBar`

```swift
@State private var encoding = "UTF-8"

LumenStatusBar {
    Text("Line 3, Column 9")
    Spacer()
    LumenStatusMenu("Encoding", selection: $encoding,
                    options: ["UTF-8", "UTF-16"]) { $0 }
}
```

### `LumenTaskCluster`

```swift
@State private var activity = LumenActivity.idle()

LumenTaskCluster([
    LumenTaskAction("Export", systemImage: "play.fill", role: .start) {
        activity = .working("Exporting photos")
    },
    LumenTaskAction("Stop", systemImage: "stop.fill", role: .stop) {
        activity = .idle()
    },
], activity: activity)
```

### `LumenToolbarStatus`

```swift
@State private var activity: LumenActivity? = .working("Importing photos", progress: 0.4)

LumenToolbarStatus(activity)
```

### `LumenActivityStatus`

```swift
LumenActivityStatus(.working("Syncing library", progress: 0.6))
```

### `LumenPanelToggles`

```swift
@State private var showsSidebar = true
@State private var showsInspector = false

LumenPanelToggles(leading: $showsSidebar, trailing: $showsInspector)
```

### `LumenPanelToggle`

```swift
@State private var showsSidebar = true

LumenPanelToggle(edge: .leading, isOn: $showsSidebar)
```

### `LumenNewItemButton`

```swift
LumenNewItemButton("New Note") { createNote() }
```

### `.lumenLaunchMenu`

```swift
@State private var isPresented = false

LumenNewItemButton { isPresented = true }
    .lumenLaunchMenu(isPresented: $isPresented, items: [
        LumenLaunchItem("Note", systemImage: "note.text", hue: .hueYellow) {
            createNote()
        },
        LumenLaunchItem("Album", systemImage: "photo.stack", hue: .hueBlue) {
            createAlbum()
        },
    ])
```

### `LumenWorkspaceToolbar`

```swift
LumenWorkspaceToolbar {
    LumenToolbarIdentity("Weather Station", subtitle: "main", systemImage: "cloud.sun.fill")
} tasks: {
    LumenTaskCluster([
        LumenTaskAction("Run", systemImage: "play.fill", role: .start) { runProject() },
        LumenTaskAction("Stop", systemImage: "stop.fill", role: .stop) {},
    ], activity: .idle())
}
```

### `LumenNavigationButtons`

```swift
@State private var page = 2

LumenNavigationButtons(canGoBack: page > 1, canGoForward: page < 5,
                       back: { page -= 1 }, forward: { page += 1 })
```

### `LumenToolbarGroup`

```swift
LumenToolbarGroup {
    Button("Open", systemImage: "folder") { openFile() }
        .help("Open")
    Button("Share", systemImage: "square.and.arrow.up") { shareFile() }
        .help("Share")
}
.labelStyle(.iconOnly)
.buttonStyle(.lumenToolbarIcon)
```

### `LumenToolbarIconMenu`

```swift
@State private var sortsByDate = true

LumenToolbarIconMenu("Sort", systemImage: "arrow.up.arrow.down", items: [
    .init("By Name", isOn: !sortsByDate) { sortsByDate = false },
    .init("By Date", isOn: sortsByDate) { sortsByDate = true },
])
```

### `LumenToolbarIcon`

```swift
let file = URL(filePath: "/tmp/Itinerary.md")

LumenToolbarIcon {
    Image(systemName: "doc")
}
.draggable(file)
.help("Drag the file")
.accessibilityLabel("File")
```

### `LumenToolbarDivider`

```swift
HStack {
    LumenToolbarIdentity("Recipes", systemImage: "book.fill")
    LumenToolbarDivider()
    LumenActivityStatus(.succeeded("All changes saved"))
}
```

### `LumenToolbarBreadcrumb`

```swift
LumenToolbarBreadcrumb(["Music", "Live Recordings"], systemImage: "music.note.list",
                       activity: .working("Scanning 16 of 92", progress: 0.17))
```

### `.lumenToolbarDimming`

```swift
Label("3 online", systemImage: "person.2.fill")
    .foregroundStyle(.green)
    .lumenToolbarDimming()
```

### `.lumenToolbarPlatter`

```swift
LibraryContent()
    .toolbar {
        ToolbarItem {
            Button("Share", systemImage: "square.and.arrow.up") { shareFile() }
        }
        .lumenToolbarPlatter(.glass)
    }
```

### `.lumenChromeStyle`

```swift
LibraryContent()
    .lumenChromeStyle(.drawn)
```

### `LumenAddressField`

```swift
@State private var digits = ""

LumenAddressField(text: $digits, hint: "Enter a hex address.") { address in
    jump(to: address)
}
```

### `.lumenBarItem`

```swift
HStack {
    Text("Now Playing")
        .font(.system(size: 13))
        .lumenBarItem("Now Playing", bar: "player", role: .label)
    Spacer()
}
```

### `LumenSourceList`

```swift
@State private var selection: String? = "all"

LumenSourceList(sections: [
    LumenSourceListSection("Library", items: [
        LumenSourceListItem(id: "all", title: "All Notes", systemImage: "note.text", count: 24),
        LumenSourceListItem(id: "pinned", title: "Pinned", systemImage: "pin", count: 3),
        LumenSourceListItem(id: "trash", title: "Trash", systemImage: "trash")
    ])
], selection: $selection)
```

### `.lumenSidebarBackground`

```swift
List {
    Text("Inbox")
    Text("Archive")
}
.lumenSidebarBackground()
```

### `.lumenSidebarToggle`

```swift
@State private var visibility = NavigationSplitViewVisibility.all

NavigationSplitView(columnVisibility: $visibility) {
    LibrarySidebar()
        .lumenSidebarToggle(columnVisibility: $visibility)
} detail: {
    LibraryContent()
}
```

### `LumenSidebarSection`

```swift
LumenSidebarSection("Playlists", actions: [
    LumenSidebarAction("New Playlist", systemImage: "plus") { addPlaylist() }
]) {
    LumenListRow("Morning", systemImage: "music.note.list")
    LumenListRow("Focus", systemImage: "music.note.list")
}
```

### `LumenSidebarCountSection`

```swift
let bookmarks = ["Chapter 1", "Appendix"]

LumenSidebarCountSection("Bookmarks", systemImage: "bookmark.fill", hue: .hueYellow,
                         count: bookmarks.count,
                         emptyMessage: "Pages you bookmark appear here.") {
    ForEach(bookmarks, id: \.self) { LumenListRow($0, systemImage: "bookmark") }
}
```

### `LumenSidebarHeader`

```swift
LumenSidebarHeader("Holiday Photos", subtitle: "248 items",
                   systemImage: "photo.stack.fill", hue: .huePink)
```

### `LumenFilterField`

```swift
@State private var query = ""
let files = ["Budget.csv", "Itinerary.md", "Packing list.txt"]

VStack(alignment: .leading) {
    LumenFilterField(text: $query, prompt: "Filter files")
    ForEach(files.filter { query.isEmpty || $0.localizedStandardContains(query) },
            id: \.self) {
        LumenListRow($0, systemImage: "doc")
    }
}
```

### `LumenFilterChips`

```swift
@State private var filter = "All"

LumenFilterChips(selection: $filter, options: ["All", "Favorites", "Recent"],
                 title: { $0 })
```

### `LumenSidebarSwitcher`

```swift
@State private var pane = "files"
@AppStorage("sidebar.panes") private var arrangement = ""

LumenSidebarSwitcher(selection: $pane, items: [
    LumenSidebarItem(id: "files", title: "Files", systemImage: "folder"),
    LumenSidebarItem(id: "search", title: "Search", systemImage: "magnifyingglass"),
    LumenSidebarItem(id: "outline", title: "Outline", systemImage: "list.bullet.indent")
], arrangement: $arrangement)
```

### `LumenSidebarPaneGrid`

```swift
@AppStorage("sidebar.panes") private var arrangement = ""

LumenSidebarPaneGrid([
    LumenSidebarItem(id: "files", title: "Files", systemImage: "folder"),
    LumenSidebarItem(id: "search", title: "Search", systemImage: "magnifyingglass"),
    LumenSidebarItem(id: "tags", title: "Tags", systemImage: "tag")
], arrangement: $arrangement)
```

### `.lumenSidebarRowInset`

```swift
@State private var isSelected = false

LumenListRow("Drafts", systemImage: "folder", isSelected: isSelected, context: .sidebar)
    .lumenSidebarRowInset(12)
    .onTapGesture { isSelected = true }
```

### `.lumenInspector`

```swift
@State private var showsInspector = true

LibraryContent()
    .lumenInspector(isPresented: $showsInspector) {
        LumenInspectorHeader("Harbor.jpg", subtitle: "JPEG image", systemImage: "photo")
        LumenInspectorSection("Information") {
            LumenPropertyRow(label: "Size", value: "2.4 MB", monospaced: false)
        }
    }
    .toolbar { LumenInspectorToggle(isPresented: $showsInspector) }
```

### `LumenInspectorHeader`

```swift
LumenInspectorHeader("Meeting notes", subtitle: "Text document",
                     systemImage: "doc.text", hue: .hueBlue)
```

### `LumenInspectorSection`

```swift
@SceneStorage("inspector.camera") private var isExpanded = true

LumenInspectorSection("Camera", systemImage: "camera.fill", hue: .hueOrange,
                      isExpanded: $isExpanded) {
    LumenPropertyRow(label: "Aperture", value: "f/2.8", monospaced: false)
    LumenPropertyRow(label: "Exposure", value: "1/250 s", monospaced: false)
}
```

### `LumenPropertyRow`

```swift
LumenPropertyRow(label: "Order", value: "A-10482")
LumenPropertyRow(label: "Status", value: "Shipped", monospaced: false)
```

### `LumenInspectorRow`

```swift
@State private var rating = 3

LumenInspectorRow("Rating") {
    Picker("Rating", selection: $rating) {
        ForEach(1...5, id: \.self) { Text("\($0)") }
    }
}
```

### `LumenMetadataRow`

```swift
LumenMetadataRow(label: "Path",
                 value: "/Volumes/Archive/Photos/2025/Harbor/IMG_0042-edited-final.jpg")
```

### `.lumenInspectorEmptyState`

```swift
@State private var selection: String?

LumenInspector {
    LumenInspectorHeader(selection ?? "", systemImage: "photo")
}
.lumenInspectorEmptyState(selection == nil, message: "Select a photo to see its details.")
```

### `LumenInspectorSummary`

```swift
LumenInspectorSummary(kind: "Order", title: "A-10482", link: "Spring sale",
                      detail: "Placed yesterday",
                      stats: [LumenStat("items", count: 3), LumenStat("parcels", count: 1)],
                      onOpenLink: { openFile() })
```

### `LumenStatsCard`

```swift
LumenStatsCard([
    LumenStat("Photos", count: 248),
    LumenStat("Videos", count: 12),
    LumenStat("Albums", count: 5)
])
```

### `LumenStatCell`

```swift
LumenStatCell(LumenStat("Songs", count: 1_204))
```

### `LumenReferenceRow`

```swift
LumenReferenceRow("Itinerary.md:12", kind: "link") { openFile() }
LumenReferenceRow("Packing list.md:3", kind: "mention") { openFile() }
```

### `LumenInspectorToggle`

```swift
@State private var showsInspector = true

LumenInspectorToggle(isPresented: $showsInspector)
```

### `LumenInspectorPane`

```swift
@State private var showsInspector = true

HSplitView {
    LibraryContent()
    if showsInspector {
        LumenInspectorPane {
            LumenInspectorHeader("Harbor.jpg", systemImage: "photo")
        }
    }
}
```

### `LumenInspector`

```swift
@State private var showsInspector = true

LibraryContent()
    .inspector(isPresented: $showsInspector) {
        LumenInspector {
            LumenInspectorHeader("Harbor.jpg", systemImage: "photo")
        }
    }
```

### `LumenListRow`

```swift
@State private var selection = "Harbor.jpg"
let files = ["Harbor.jpg", "Garden.jpg"]

ForEach(files, id: \.self) { file in
    LumenListRow(file, detail: "JPEG image", systemImage: "photo",
                 isSelected: selection == file)
        .onTapGesture { selection = file }
}
```

### `LumenTable`

```swift
struct Track: Identifiable {
    let id: Int
    let title: String
    let length: String
}

@State private var selection: Set<Track.ID> = []
@State private var playing: Set<Track.ID> = []
let tracks = [Track(id: 1, title: "Morning", length: "3:12"),
              Track(id: 2, title: "Harbor", length: "4:05")]

LumenTable(tracks, selection: $selection, columns: [
    .text("Title") { $0.title },
    .text("Length", width: 80, alignment: .trailing) { $0.length }
])
.onOpen { playing = $0 }
.rowMenu { tracks in
    Button("Play") { playing = tracks }
}
```

### `LumenOutline`

```swift
struct Chapter: Identifiable {
    let id: String
    var parts: [Chapter]?
}

@State private var expanded: Set<String> = ["Garden"]
@State private var selection: Set<String> = []
let book = [Chapter(id: "Garden", parts: [Chapter(id: "Soil"), Chapter(id: "Seeds")]),
            Chapter(id: "Index")]

LumenOutline(book, children: \.parts, expanded: $expanded, selection: $selection) {
    LumenListRow($0.id, systemImage: "doc.text")
}
.rowMenu { chapters in
    Button("Print") { print(chapters) }
}
```

### `LumenTableText`

```swift
struct File: Identifiable {
    let id: Int
    let name: String
}

@State private var selection: File.ID?

LumenTable([File(id: 1, name: "Itinerary.md")], selection: $selection, columns: [
    LumenTableColumn("Name") { file in
        HStack {
            Image(systemName: "doc")
            LumenTableText(file.name, truncationMode: .middle)
        }
    }
])
```

### `LumenSectionHeader`

```swift
LumenSectionHeader(title: "Recent Orders") {
    Button("Show All") { openFile() }
}
```

### `LumenPageHeader`

```swift
LumenPageHeader("Orders", subtitle: "Everything placed this month.",
                systemImage: "shippingbox") {
    Button("Export…") { openFile() }
}
```

### `LumenCollection`

```swift
@State private var selection: String?
@State private var sort = LumenCollectionSort.title
let albums = [
    LumenCollectionItem(id: "a1", title: "Holiday", detail: "48 photos", systemImage: "photo"),
    LumenCollectionItem(id: "a2", title: "Garden", detail: "12 photos", systemImage: "photo")
]

LumenCollection(albums, mode: .grid, selection: $selection, sort: $sort) { _ in
    openFile()
}
```

### `LumenCollectionControls`

```swift
@State private var mode = LumenCollectionMode.grid
@State private var size = 120.0
@State private var selection: String?
@State private var sort = LumenCollectionSort.title

VStack {
    LumenCollectionControls(mode: $mode, size: $size)
    LumenCollection([LumenCollectionItem(id: "a1", title: "Holiday")], mode: mode,
                    size: size, selection: $selection, sort: $sort) { _ in openFile() }
}
```

### `LumenStatusRow`

```swift
LumenStatusRow("Library", value: "~/Music/Library", monospaced: true,
               action: LumenBarAction("Show in Finder") { openFile() })
```

### `LumenMasterDetail`

```swift
@State private var selection: String? = "import"

LumenMasterDetail([
    LumenMasterSection("Events", items: [
        LumenMasterItem(id: "import", title: "After import", isConfigured: true),
        LumenMasterItem(id: "export", title: "After export")
    ])
], selection: $selection) { item in
    Text("Options for \(item.title)")
}
.frame(height: 240)
```

### `LumenChecklistTree`

```swift
@State private var checked: Set<String> = ["trip/plan"]
@State private var selection: String?

LumenChecklistTree([
    LumenChecklistNode(id: "trip", title: "Trip", systemImage: "folder"),
    LumenChecklistNode(id: "trip/plan", title: "Itinerary.md", depth: 1),
    LumenChecklistNode(id: "trip/bags", title: "Packing list.md", depth: 1)
], checked: $checked, selection: $selection)
```

### `LumenOutlineControls`

```swift
@State private var mode = LumenOutlineMode.tree
@State private var depth = 2
@State private var sortsAlphabetically = false

LumenOutlineControls(mode: $mode, depth: $depth,
                     sortsAlphabetically: $sortsAlphabetically)
```

### `LumenDetailHeader`

```swift
LumenDetailHeader("Sepia Filters", summary: "Warm tones for your photos.",
                  systemImage: "camera.filters", categories: ["Photo"],
                  meta: ["Version 2.1"],
                  primary: LumenBarAction("Install") { openFile() })
```

### `LumenCarousel`

```swift
let themes = ["Dawn", "Dusk", "Forest"]

LumenCarousel("New Themes", ids: themes) { name in
    LumenItemCard(name, summary: "A color theme.", systemImage: "paintpalette",
                  state: .installed)
        .frame(width: 260)
}
```

### `LumenItemCard`

```swift
@State private var state = LumenItemState.available

LumenItemCard("Sepia Filters", summary: "Warm tones for your photos.",
              systemImage: "camera.filters", state: state,
              onInstall: { state = .installed })
```

### `LumenProcessList`

```swift
@State private var selection: Int32?

LumenProcessList([
    LumenProcess(pid: 412, name: "PhotoImporter", path: "/usr/local/bin/importer"),
    LumenProcess(pid: 97, name: "indexer", user: "root", isPrivileged: true)
], selection: $selection) { _ in openFile() }
```

### `.lumenRowBackground`

```swift
@State private var isSelected = true
@State private var isHovered = false
@Environment(\.appearsActive) private var appearsActive

HStack {
    Text("Harbor")
    Spacer()
    Text("4:05")
}
.padding(6)
.lumenRowBackground(.resolve(isSelected: isSelected, isHovered: isHovered,
                             isActiveWindow: appearsActive))
.onHover { isHovered = $0 }
.onTapGesture { isSelected.toggle() }
```

### `LumenBanner`

```swift
@State private var isShown = true

if isShown {
    LumenBanner("Only 2 GB are left on this disk.", title: "Almost full", tone: .warning,
                actionTitle: "Free Up Space…", action: { showStorage() },
                onDismiss: { isShown = false })
}
```

### `.lumenNotices`

```swift
@State private var notices = [
    LumenNotice(source: "Updates", title: "Version 2.1 is ready",
                message: "It installs when you quit.",
                primary: LumenBarAction("Install Now") { installUpdate() },
                secondary: LumenBarAction("Later") {})
]

LibraryContent()
    .lumenNotices($notices)
```

### `.lumenToasts`

```swift
@State private var toasts = LumenToastCenter()

Button("Delete Draft") {
    toasts.post(LumenToast(title: "Draft deleted", tone: .success,
                           action: .init("Undo") { restoreDraft() }))
}
.frame(maxWidth: .infinity, maxHeight: .infinity)
.lumenToasts(toasts)
```

### `LumenEmptyState`

```swift
VStack {
    LumenEmptyState.inline("No recent files")
    LumenEmptyState(systemImage: "photo", title: "No photos",
                    message: "Photos you import appear here.",
                    link: LumenAction("Import Photos…") { importPhotos() })
}
```

### `LumenLoadingState`

```swift
LumenLoadingState("Importing photos", message: "120 of 300", progress: 0.4,
                  onCancel: { cancelImport() })
```

### `LumenErrorState`

```swift
LumenErrorState("Couldn’t open the file", message: "It was moved or deleted.",
                recovery: "Choose the file again.", onRetry: { openFile() })
```

### `LumenProgressBar`

```swift
@State private var done: Double? = 0.6

VStack(alignment: .leading) {
    Text("Exporting album")
    LumenProgressBar(done)
}
.frame(width: 220)
```

### `LumenProgressRing`

```swift
HStack {
    LumenProgressRing(progress: nil)
        .frame(width: 16, height: 16)
    Text("Syncing notes")
}
```

### `LumenJobList`

```swift
@State private var jobs = [
    LumenJob(id: "export", "Export album", state: .running(progress: 0.4)),
    LumenJob(id: "upload", "Upload photos", state: .failed("The server didn’t answer.")),
]

LumenJobList(jobs, onCancel: { cancelJob($0) }, onRetry: { retryJob($0) })
```

### `LumenStatusLabel`

```swift
HStack {
    Text("Nightly backup")
    Spacer()
    LumenStatusLabel("Ready", tone: .statusSuccess)
}
```

### `LumenEmptyHero`

```swift
LumenEmptyHero("No album open", message: "Open an album to start editing.",
               systemImage: "photo.on.rectangle",
               primary: LumenBarAction("Open Album…") { openFile() },
               secondary: [LumenBarAction("New Album") {}],
               recents: [LumenRecentItem(title: "Summer", detail: "~/Pictures/Summer")],
               onOpenRecent: { _ in openFile() })
```

### `LumenStatusStrip`

```swift
LumenStatusStrip(
    status: LumenStripStatus("Saved", tone: .statusSuccess),
    chips: [LumenStripChip("Truncated", help: "Only the first 1,000 lines are shown.")],
    actions: [LumenBarAction("Copy", systemImage: "doc.on.doc") { copyText() }]
) {
    Text("orders.csv")
}
```

### `LumenStatusMenu`

```swift
@State private var encoding = "UTF-8"

LumenStatusMenu("Encoding", selection: $encoding, options: ["UTF-8", "UTF-16"]) { $0 }
```

### `.lumenFloatingStatus`

```swift
EditorContent()
    .lumenFloatingStatus {
        Text("Ln 12, Col 4")
        Text("UTF-8")
        Text("Spaces: 4")
    } folded: {
        Text("Ln 12, Col 4")
    }
```

### `.lumenStatePlacement`

```swift
HStack(alignment: .top) {
    LumenLoadingState("Loading orders")
    LumenErrorState("No connection", message: "Invoices could not be loaded.")
}
.lumenStatePlacement(.top)
```

### `.lumenEmptyMessage`

```swift
LumenLogConsole([])
    .lumenEmptyMessage("Nothing has been imported yet")
```

### `.lumenStatusSymbol`

```swift
@State private var isDone = false

Button {
    isDone.toggle()
} label: {
    Image(systemName: isDone ? "checkmark.circle.fill" : "clock")
        .lumenStatusSymbol(value: isDone)
}
.accessibilityLabel(isDone ? "Done" : "Waiting")
```

### `.lumenPrimary`, `LumenPrimaryButtonStyle`

```swift
Button("Place Order") { placeOrder() }
    .buttonStyle(.lumenPrimary)
```

### `.lumenBordered`, `LumenBorderedButtonStyle`

```swift
@State private var showsFilters = false

Button("Filters…") { showsFilters = true }
    .buttonStyle(.lumenBordered)
    .popover(isPresented: $showsFilters) {
        Text("Filter options").padding()
    }
```

### `.lumenQuiet`, `LumenQuietButtonStyle`

```swift
HStack {
    Button("Later") {}
        .buttonStyle(.lumenQuiet)
    Button("Install") { installUpdate() }
        .buttonStyle(.lumenPrimary)
}
```

### `.lumenPanelIcon`, `LumenPanelIconButtonStyle`

```swift
@State private var isPinned = false

Button("Pin", systemImage: isPinned ? "pin.fill" : "pin") { isPinned.toggle() }
    .labelStyle(.iconOnly)
    .buttonStyle(.lumenPanelIcon(isOn: isPinned))
    .lumenFocusRing()
    .help("Pin")
```

### `.lumenToolbarIcon`, `LumenToolbarIconButtonStyle`

```swift
Button("Share", systemImage: "square.and.arrow.up") { shareSelection() }
    .labelStyle(.iconOnly)
    .buttonStyle(.lumenToolbarIcon)
    .lumenFocusRing()
    .help("Share")
```

### `.lumenTinted`, `LumenTintedButtonStyle`

```swift
Button("Rescan Library") { rescanLibrary() }
    .buttonStyle(.lumenTinted)
```

### `.lumenPlain`, `LumenPlainButtonStyle`

```swift
Button {
    openAlbum()
} label: {
    VStack {
        Image(systemName: "photo.stack")
            .font(.largeTitle)
        Text("Summer")
    }
}
.buttonStyle(.lumenPlain)
.lumenFocusRing()
```

### `LumenPullDownButton`

```swift
LumenPullDownButton("Add", systemImage: "plus") {
    Button("New Note") { addNote() }
    Button("New Folder") {}
}
```

### `LumenInfoButton`

```swift
HStack {
    Text("Offline copies")
    LumenInfoButton("Offline copies",
                    message: "Downloaded albums play without a network connection.")
}
```

### `LumenHelpButton`

```swift
HStack {
    Text("Keep originals")
    LumenHelpButton("The unedited file stays beside the edited one.")
}
```

### `.lumenFocusRing`

```swift
Button("Show All") { showAll() }
    .buttonStyle(.plain)
    .lumenFocusRing()
```

### `.lumenCompactControl`

```swift
Button("12 selected") { showAll() }
    .buttonStyle(.plain)
    .padding(.horizontal, 8)
    .padding(.vertical, 3)
    .lumenCompactControl()
    .lumenFocusRing()
```

### `.lumenCheckbox`, `LumenCheckboxStyle`

```swift
@State private var showsLineNumbers = true

Toggle("Show line numbers", isOn: $showsLineNumbers)
    .toggleStyle(.lumenCheckbox)
```

### `LumenSwitch`

```swift
@State private var syncs = true

HStack {
    Text("Sync library")
    Spacer()
    LumenSwitch(isOn: $syncs, label: "Sync library")
}
```

### `LumenPopUp`

```swift
@State private var format = "JPEG"

LumenPopUp(selection: $format, options: ["JPEG", "PNG", "TIFF"]) { $0 }
```

### `LumenPopUpLabel`

```swift
Menu {
    Button("Summer") {}
    Divider()
    Button("New Album…") { newAlbum() }
} label: {
    LumenPopUpLabel("Summer", width: 160)
}
.menuStyle(.button)
.buttonStyle(.plain)
.menuIndicator(.hidden)
```

### `LumenSegmentedControl`

```swift
@State private var size = "Medium"

LumenSegmentedControl(selection: $size, options: ["Small", "Medium", "Large"]) { $0 }
```

### `LumenRadioGroup`

```swift
@State private var choice = "all"

LumenRadioGroup(selection: $choice, options: ["all", "selected"]) {
    $0 == "all" ? "Export every photo" : "Export only the selected photos"
}
```

### `LumenRadioButton`

```swift
@State private var isPortrait = true

HStack {
    LumenRadioButton("Portrait", isSelected: isPortrait) { isPortrait = true }
    LumenRadioButton("Landscape", isSelected: !isPortrait) { isPortrait = false }
}
```

### `LumenCheckboxGrid`

```swift
@State private var title = true
@State private var artist = true
@State private var year = false
@State private var genre = false

LumenCheckboxGrid([
    LumenCheckboxItem("Title", isOn: $title),
    LumenCheckboxItem("Artist", isOn: $artist),
    LumenCheckboxItem("Year", isOn: $year),
    LumenCheckboxItem("Genre", isOn: $genre),
])
```

### `LumenDependentGroup`

```swift
@State private var backsUp = true
@State private var includesVideos = false

VStack(alignment: .leading) {
    Toggle("Back up photos", isOn: $backsUp)
        .toggleStyle(.lumenCheckbox)
    LumenDependentGroup(enabled: backsUp) {
        Toggle("Include videos", isOn: $includesVideos)
            .toggleStyle(.lumenCheckbox)
    }
}
```

### `LumenInheritedPicker`

```swift
@State private var format: String?

LumenInheritedPicker(selection: $format, options: ["JPEG", "PNG"], inherited: "JPEG") { $0 }
```

### `LumenTextField`

```swift
@State private var title = "Morning walk"

LumenTextField("Photo title", text: $title, onSubmit: { saveTitle(title) })
```

### `LumenNumberField`

```swift
@State private var copies = 2

LumenNumberField(value: $copies, in: 1...99, unit: "copies")
```

### `LumenComboField`

```swift
@State private var genre = "Jazz"

LumenComboField(text: $genre, suggestions: ["Classical", "Jazz", "Folk"], prompt: "Genre")
```

### `LumenSlider`

```swift
@State private var volume = 60.0

LumenSlider(value: $volume, in: 0...100, step: 5, showsField: true, unit: "%")
```

### `LumenDateField`

```swift
@State private var due = Date.now

LumenDateField(selection: $due, style: .graphicalPopover)
```

### `LumenDateRangeField`

```swift
@State private var trip = Date.now..<Date.now

LumenDateRangeField(selection: $trip)
```

### `LumenTimeField`

```swift
@State private var reminder = Date.now

LumenTimeField(selection: $reminder)
```

### `LumenTokenField`

```swift
@State private var tags = ["travel", "family"]

LumenTokenField(tokens: $tags, prompt: "Add tag", suggestions: ["travel", "work", "garden"])
```

### `LumenStepper`

```swift
@State private var guests = 2.0

LumenStepper(value: $guests, in: 1...12, formatter: { "\($0.formatted()) guests" })
```

### `LumenListEditor`

```swift
@State private var ignored = ["*.tmp", "*.log"]

LumenListEditor(items: $ignored, addPrompt: "Add pattern", monospaced: true)
```

### `LumenSentenceRow`

```swift
@State private var limits = true
@State private var speed = 500

LumenSentenceRow(isOn: $limits, label: "Limit uploads") {
    LumenSentenceText("Limit uploads to")
    LumenNumberField(value: $speed, in: 50...5000, step: 50)
    LumenSentenceText("KB/s")
}
```

### `LumenKeyValueEditor`

```swift
@State private var fields = [
    LumenKeyValue(key: "artist", value: "Unknown"),
    LumenKeyValue(key: "year", value: "2024")
]

LumenKeyValueEditor(entries: $fields)
```

### `LumenShortcutRecorder`

```swift
@State private var shortcut: KeyboardShortcut? = KeyboardShortcut("n", modifiers: .command)

LumenShortcutRecorder(shortcut: $shortcut)
```

### `.lumenExactText`

```swift
@State private var licenseKey = ""

LumenTextField("License key", text: $licenseKey, monospaced: true)
    .lumenExactText()
```

### `.lumenFieldStyle`

```swift
@State private var caption = ""

TextField("Caption", text: $caption)
    .lumenFieldStyle(.plain)
    .font(.title3)
```

### `LumenRuleEditor`

```swift
@State private var match = LumenRuleMatch.all
@State private var conditions = [
    LumenRuleCondition(field: "Name", comparison: "contains", value: "draft")
]

LumenRuleEditor(match: $match, conditions: $conditions, fields: ["Name", "Kind"],
                comparisons: { _ in ["is", "contains"] })
```

### `LumenCompletionList`

```swift
@State private var selection: String? = "swift.print"

LumenCompletionList([
    LumenCompletion(id: "swift.print", "print", detail: "(String)", kind: .function),
    LumenCompletion(id: "task.priority", "priority", detail: "Int", kind: .property)
], typed: "pri", selection: $selection, onAccept: { insert($0.name) })
```

### `LumenColorWell`

```swift
@State private var highlight = Color.yellow

LumenColorWell("Highlight", color: $highlight)
```

### `LumenHueSwatchPicker`

```swift
@State private var hue = LumenToken.hueBlue

LumenHueSwatchPicker(selection: $hue)
```

### `LumenHuePickerButton`

```swift
@State private var hue = LumenToken.hueGreen

LumenHuePickerButton("Folder Color", selection: $hue)
```

### `LumenCodeFontPicker`

```swift
@AppStorage("editor.codeFont") private var codeFont = LumenCodeFont.standard

LumenCodeFontPicker(selection: $codeFont)
```

### `LumenFontPicker`

```swift
@State private var family = "Menlo"
@State private var style = "Regular"
@State private var size = 14.0

LumenFontPicker(family: $family, style: $style, size: $size)
```

### `LumenIconPicker`

```swift
@State private var icon = "book"

LumenIconPicker(selection: $icon, choices: [
    LumenIconChoice(id: "book", systemImage: "book.fill", hue: .hueBlue),
    LumenIconChoice(id: "star", systemImage: "star.fill", hue: .hueYellow),
    LumenIconChoice(id: "leaf", systemImage: "leaf.fill", hue: .hueGreen)
])
```

### `LumenColorGrid`

```swift
@State private var colors: [[Color]] = [[.black, .gray], [.red, .pink]]

LumenColorGrid(rows: ["Text", "Accent"], columns: ["Normal", "Bright"]) { row, column in
    $colors[row][column]
}
```

### `LumenSwatchStrip`

```swift
HStack {
    LumenSwatchStrip([.red, .orange, .yellow, .green, .blue])
    Text("Sunset")
}
```

### `LumenSwatchMenuLabel`

```swift
@State private var scheme = "sunset"

Menu("Color Scheme") {
    Button { scheme = "sunset" } label: {
        LumenSwatchMenuLabel("Sunset", colors: [.red, .orange, .yellow])
    }
    Button { scheme = "ocean" } label: {
        LumenSwatchMenuLabel("Ocean", colors: [.blue, .teal, .mint])
    }
}
```

### `LumenSettingsPane`

```swift
@State private var reopens = true

LumenSettingsPane("General", systemImage: "gearshape.fill", hue: .hueGraphite,
                  summary: "How the app starts.") {
    Toggle("Reopen windows from last time", isOn: $reopens)
}
```

### `LumenSettingsRow`

```swift
@State private var savesDrafts = true

// `.rich` is the pane style made for these rows.
LumenSettingsPane("Writing", systemImage: "pencil", hue: .hueBlue, style: .rich) {
    LumenSettingsRow("Autosave", description: "Saves notes as you type.") {
        Toggle("Autosave", isOn: $savesDrafts).toggleStyle(.switch)
    }
}
```

### `LumenSettingsSidebarView`

```swift
// The whole content of the `Settings` scene; see `.lumenSettingsScene`.
LumenSettingsSidebarView([
    LumenSettingsCategory(id: "app.general", title: "General", systemImage: "gearshape.fill",
                          hue: .hueGraphite) { GeneralPane() },
    LumenSettingsCategory(id: "app.sync", title: "Sync", systemImage: "arrow.clockwise",
                          hue: .hueTeal, keywords: ["account"]) { SyncPane() },
])
```

### `.lumenSettingsScene`

```swift
Settings {
    LumenSettingsSidebarView([
        LumenSettingsCategory(id: "app.general", title: "General",
                              systemImage: "gearshape.fill",
                              hue: .hueGraphite) { GeneralPane() },
    ])
}
.lumenSettingsScene()
```

### `.lumenSettingsTab`

```swift
// The content of the `Settings` scene.
TabView {
    GeneralPane()
        .lumenSettingsTab("General", systemImage: "gearshape.fill", hue: .hueGraphite)
    SyncPane()
        .lumenSettingsTab("Sync", systemImage: "arrow.clockwise", hue: .hueTeal)
}
```

### `LumenAppearanceSettings`

```swift
// Put `.lumenDensityRoot()` on the app's windows so the density choice reaches them.
LumenAppearanceSettings()
```

### `LumenSettingsTextRow`

```swift
@State private var folder = "~/Music/Library"

Form {
    LumenSettingsTextRow("Library folder", text: $folder, monospaced: true)
}
.formStyle(.grouped)
```

### `LumenSettingsNumberRow`

```swift
@State private var interval = 30

Form {
    LumenSettingsNumberRow("Save every", value: $interval, in: 5...600, unit: "seconds",
                           step: 5)
}
.formStyle(.grouped)
```

### `LumenSettingsButtonRow`

```swift
Form {
    LumenSettingsButtonRow {
        Button("Restore Defaults") { restoreDefaults() }
        Button("Sync Now") { syncNow() }
    }
}
.formStyle(.grouped)
```

### `LumenSettingsStatusRow`

```swift
Form {
    LumenSettingsStatusRow("Backup", detail: "The last backup finished today.",
                           tone: .success)
}
.formStyle(.grouped)
```

### `LumenSettingsEmptyRow`

```swift
Form {
    LumenSettingsEmptyRow("No folders added", detail: "Add a folder to watch for photos.",
                          actionTitle: "Add Folder…") { addFolder() }
}
.formStyle(.grouped)
```

### `LumenIntegrationRow`

```swift
@State private var isOn = true

LumenSettingsCard {
    LumenIntegrationRow(isOn: $isOn, name: "Spell Checker", detail: "Checks notes as you type",
                        status: .running, onRefresh: { checkAgain() })
}
```

### `LumenSettingsCard`

```swift
@State private var includesSubfolders = true
@State private var showsHidden = false

LumenSettingsCard {
    Toggle("Include subfolders", isOn: $includesSubfolders)
    Toggle("Show hidden files", isOn: $showsHidden)
}
```

### `LumenSettingsGroup`

```swift
@State private var path = ""

LumenSettingsGroup {
    LumenSettingsRow("Export folder", description: "Where finished files are saved.") {
        Button("Choose…") { chooseFolder() }
    }
    TextField("Folder path", text: $path)
}
```

### `LumenSettingsHeader`

```swift
LumenSettingsHeader("Appearance", systemImage: "paintpalette.fill", hue: .hueViolet,
                    summary: "Theme, color and density.")
```

### `.lumenSettingsQuery`

```swift
@State private var query = ""
@State private var playsSounds = true

VStack {
    TextField("Search Settings", text: $query)
    LumenSettingsRow("Play sounds") {
        Toggle("Play sounds", isOn: $playsSounds)
    }
    .lumenSettingsQuery(query)
}
```

### `.lumenSettingsPreferredSize`

```swift
LumenSettingsSidebarView([
    LumenSettingsCategory(id: "app.general", title: "General", systemImage: "gearshape.fill",
                          hue: .hueGraphite) { GeneralPane() },
])
.lumenSettingsPreferredSize(CGSize(width: 900, height: 600))
```

### `LumenSheet`

```swift
@State private var isPresented = false
@State private var name = ""

Button("New Playlist…") { isPresented = true }
    .sheet(isPresented: $isPresented) {
        LumenSheet("New Playlist", systemImage: "music.note.list",
                   onCancel: { isPresented = false },
                   primary: LumenBarAction("Create", isEnabled: !name.isEmpty) {
                       createPlaylist(name)
                       isPresented = false
                   }) {
            LumenFormRow("Name") { LumenTextField(text: $name) }
        }
        .frame(width: 420, height: 220)
    }
```

### `LumenFormSection`

```swift
@State private var title = "Summer"
@State private var copies = 1

LumenFormSection("Print") {
    LumenFormRow("Title") { LumenTextField(text: $title) }
    LumenFormRow("Copies") { LumenNumberField(value: $copies, in: 1...20) }
}
```

### `LumenFieldList`

```swift
@State private var address = "files.example.com"
@State private var password = ""

LumenFieldList("Home Server", systemImage: "server.rack", hue: .hueGreen) {
    LumenFieldRow("Address", text: $address)
    LumenFieldRow("Password", text: $password, secure: true)
}
```

### `LumenInlineField`

```swift
@State private var folder = "Photos"

LumenFieldRow("Folder") {
    HStack {
        LumenInlineField(text: $folder, prompt: "(optional)")
        Button("Choose…") { chooseFolder() }
    }
}
```

### `.lumenCommandPalette`

```swift
@State private var showsPalette = false

LibraryContent()
    .lumenCommandPalette(isPresented: $showsPalette, commands: [
        LumenCommand(id: "note.new", "New Note", category: "File",
                     systemImage: "square.and.pencil") { newNote() },
        LumenCommand(id: "note.export", "Export as PDF", category: "File",
                     systemImage: "square.and.arrow.up") { exportNote() },
    ])
```

### `LumenViewCommands`

```swift
// Add to a scene with `.commands`. Panel items act on windows using `.lumenPanelCommands`.
LumenViewCommands()
```

### `.lumenMenuOwnsShortcuts`

```swift
LibraryContent()
    .lumenMenuOwnsShortcuts()
```

### `LumenFindPanel`

```swift
@State private var query = LumenFindQuery()
@State private var scope = "All Notes"

LumenFindPanel(query: $query, scope: $scope, scopes: ["All Notes", "Open Notes"],
               scopeTitle: { $0 }, onFind: { find(query) },
               onReplaceAll: { replaceAll(query) })
```

### `LumenSearchResults`

```swift
@State private var collapsed: Set<String> = []

LumenSearchResults([
    LumenSearchFile(id: "notes/trip.txt", name: "trip.txt", matches: [
        LumenSearchMatch(line: 4, text: "Book the train to the coast", ranges: [9..<14]),
    ]),
], collapsed: $collapsed) { file, match in
    open(file.id, line: match.line)
}
```

### `.lumenShortcutsSheet`

```swift
// Also add `LumenShortcutsCommands()` to the scene: it opens this sheet (⌘/).
LibraryContent()
    .lumenShortcutsSheet(groups: [
        LumenShortcutGroup(id: "file", title: "File", shortcuts: [
            LumenShortcut(id: "note.new", title: "New Note", shortcut: .init("n")),
        ]),
    ])
```

### `LumenShortcutsCommands`

```swift
LumenShortcutsCommands()
```

### `LumenKeycap`

```swift
HStack {
    Text("Search the library")
    LumenKeycap(KeyboardShortcut("f", modifiers: [.command, .shift]))
}
```

### `LumenHighlightedText`

```swift
@State private var query = "sun"

VStack(alignment: .leading) {
    TextField("Filter", text: $query)
    LumenHighlightedText("Sunset over the harbor", matching: query)
}
```

### `.lumenGoToLine`

```swift
@State private var showsGoToLine = false

LibraryContent()
    .toolbar { Button("Go to Line…") { showsGoToLine = true } }
    .lumenGoToLine(isPresented: $showsGoToLine) { line, column in
        jump(to: line, column: column)
    }
```

### `.lumenInputPalette`

```swift
@State private var asksForPage = false

LibraryContent()
    .toolbar { Button("Go to Page…") { asksForPage = true } }
    .lumenInputPalette(isPresented: $asksForPage, placeholder: "Page number",
                       systemImage: "number", isValid: { Int($0) != nil }) { text in
        showPage(Int(text) ?? 1)
    }
```

### `LumenShortcutsSheet`

```swift
LumenShortcutsSheet(groups: [
    LumenShortcutGroup(id: "playback", title: "Playback", shortcuts: [
        LumenShortcut(id: "play", title: "Play or Pause", shortcut: .init(.space)),
    ]),
])
```

### `.lumenShortcutsPreferredSize`

```swift
LumenShortcutsSheet(groups: LumenShortcutsCommands.shortcutGroups)
    .lumenShortcutsPreferredSize(CGSize(width: 480, height: 400))
```

### `LumenCommandPalette`

```swift
LumenCommandPalette([
    LumenCommand(id: "order.new", "New Order", category: "Orders",
                 systemImage: "plus") { newOrder() },
], onDismiss: { closePanel() })
```

### `.lumenCommandPaletteSize`

```swift
@State private var showsPalette = false

LibraryContent()
    .lumenCommandPalette(isPresented: $showsPalette, commands: [
        LumenCommand(id: "note.new", "New Note", category: "File",
                     systemImage: "square.and.pencil") { newNote() },
    ])
    .lumenCommandPaletteSize(width: 700, maximumListHeight: 460)
```

### `LumenInputPalette`

```swift
LumenInputPalette("Playlist name", systemImage: "music.note.list",
                  help: "Press Return to create it.",
                  onSubmit: { createPlaylist($0) })
```

### `.lumenInputPaletteSize`

```swift
LumenInputPalette("Web address", systemImage: "link", onSubmit: { openAddress($0) })
    .lumenInputPaletteSize(width: 640, maximumContentHeight: nil)
```

### `LumenMenuLabel`

```swift
Menu("Actions") {
    Button { duplicate() } label: {
        LumenMenuLabel("Duplicate", systemImage: "doc.on.doc.fill", hue: .hueBlue)
    }
    Button(role: .destructive) { delete() } label: {
        LumenMenuLabel("Delete", systemImage: "trash.fill", hue: .hueRed)
    }
}
```

### `.lumenPopover`

```swift
@State private var showsDetails = false

Button("Photo Details") { showsDetails = true }
    .lumenPopover(isPresented: $showsDetails, title: "Harbor at dusk",
                  subtitle: "4032 × 3024", systemImage: "photo") {
        Text("Taken on June 3 and edited once.")
    }
```

### `LumenPopoverContent`

```swift
@State private var isExporting = false

Button("Export…") { isExporting = true }
    .popover(isPresented: $isExporting) {
        LumenPopoverContent("Export Playlist", systemImage: "square.and.arrow.up") {
            Text("Saves the track list as a text file.")
        } footer: {
            Button("Cancel") { isExporting = false }
            Button("Export") { exportPlaylist() }.keyboardShortcut(.defaultAction)
        }
    }
```

### `.lumenCommandMenu`

```swift
@State private var showsMenu = false

Button("Add") { showsMenu = true }
    .lumenCommandMenu(isPresented: $showsMenu, entries: [
        .item(id: "add.note", "Note", subtitle: "A blank page",
              systemImage: "note.text", hue: .hueYellow) { addNote() },
        .separator(),
        .item(id: "add.import", "Import Files…",
              systemImage: "square.and.arrow.down", hue: .hueBlue) { importFiles() },
    ])
```

### `LumenCommandMenu`

```swift
LumenCommandMenu([
    .section("Sort By"),
    .item(id: "sort.name", "Name", isChecked: true) { sort(by: "name") },
    .item(id: "sort.date", "Date Added") { sort(by: "date") },
], onDismiss: { closePanel() })
```

### `.lumenCommandMenuMaximumHeight`

```swift
LumenCommandMenu((1...30).map { number in
    .item(id: "chapter.\(number)", "Chapter \(number)")
})
.lumenCommandMenuMaximumHeight(240)
```

### `LumenBadge`

```swift
LumenBadge("Shipped", systemImage: "checkmark.circle.fill", tone: .success)
```

### `LumenCount`

```swift
LumenListRow("Inbox", systemImage: "tray") {
    LumenCount(12)
}
```

### `LumenTag`

```swift
LumenTag("Recipes", token: .hueOrange)
```

### `LumenPill`

```swift
HStack {
    LumenPill(label: "version", value: "2.1.0")
    LumenPill(label: "songs", value: "48", style: .metric)
}
```

### `LumenSymbolBadge`

```swift
LumenSymbolBadge(systemImage: "photo", token: .hueTeal, label: "Image")
```

### `LumenSelectableText`

```swift
private let report = "Import finished.\n128 photos added.\n2 duplicates skipped."

LumenSelectableText(report, accessibilityLabel: "Import report")
    .frame(height: 120)
```

### `LumenRichTextView`

```swift
@State private var note = AttributedString("Bring the tickets.")

LumenRichTextView(text: $note, showsFormatBar: true)
```

### `.lumenTagTint`

```swift
LumenListRow("Tax papers", systemImage: "doc")
    .lumenTagTint(.orange)
```

### `.lumenNumericText`

```swift
@State private var plays = 41

Button { plays += 1 } label: {
    Text("\(plays) plays")
        .lumenNumericText(value: plays)
}
```

### `LumenSymbol`

```swift
HStack {
    LumenSymbol("folder")
    Text("Documents")
}
```

### `LumenIconTile`

```swift
HStack {
    LumenIconTile("music.note", hue: .huePink)
    Text("Playlists")
}
```

### `.lumenIconRole`

```swift
Button {
    showLibrary()
} label: {
    LumenIconTile("books.vertical", hue: .hueBlue, size: 28, label: "Library")
        .lumenIconRole(.control)
}
.buttonStyle(.lumenPlain)
```

### `LumenGlyphView`

```swift
LumenGlyphView(.lens, size: 48, label: "Search")
```

### `.lumenIconOnlyControl`

```swift
Button {
    addItem()
} label: {
    Image(systemName: "plus")
        .frame(width: 24, height: 24)
        .contentShape(.rect)
}
.buttonStyle(.plain)
.accessibilityLabel("Add")
.lumenIconOnlyControl("Add")
```

### `LumenBarChart`

```swift
@State private var orders = [
    LumenChartDatum(label: "Mon", value: 12),
    LumenChartDatum(label: "Tue", value: 18),
    LumenChartDatum(label: "Wed", value: 9)
]

LumenBarChart(orders)
    .frame(height: 180)
```

### `LumenLineChart`

```swift
@State private var photos = [
    LumenChartDatum(label: "Jan", value: 40),
    LumenChartDatum(label: "Feb", value: 65),
    LumenChartDatum(label: "Mar", value: 52)
]

LumenLineChart(photos)
    .frame(height: 180)
```

### `LumenHistogram`

```swift
private let minutes = [2.1, 2.8, 3.0, 3.2, 3.4, 3.5, 4.1, 4.4, 5.9]

LumenHistogram(values: minutes, binCount: 4)
    .frame(height: 180)
```

### `.lumenChartStyle`

```swift
Chart {
    AreaMark(x: .value("Day", 1), y: .value("Steps", 4200))
    AreaMark(x: .value("Day", 2), y: .value("Steps", 6100))
    AreaMark(x: .value("Day", 3), y: .value("Steps", 5300))
}
.lumenChartStyle()
.frame(height: 180)
```

### `LumenCodeListing`

```swift
let lines = [
    [LumenCodeRun("func", LumenToken.Code.keyword), LumenCodeRun(" total() -> Int {")],
    [LumenCodeRun("    return", LumenToken.Code.keyword), LumenCodeRun(" prices.sum")],
    [LumenCodeRun("}")]
]

// The colors need the code pack in your registry: `LumenRegistry(packs: [.core, .code])`.
LumenCodeListing(lines, currentLine: 1, firstLineNumber: 12)
```

### `LumenLogConsole`

```swift
@State private var entries = [
    LumenLogEntry(date: .now, source: "sync", message: "Uploaded 12 photos"),
    LumenLogEntry(date: .now, source: "sync", level: .error, message: "beach.jpg is too large")
]

LumenLogConsole(entries, onClear: { entries = [] })
```

### `LumenLogFilterBar`

```swift
@State private var source: String?
@State private var query = ""
@State private var filter = LumenLogFilter.all

VStack(spacing: 0) {
    LumenLogFilterBar(sources: ["sync", "import"], source: $source, query: $query,
                      filter: $filter, onClear: { clearLog() })
    FilteredLog(source: source, query: query, filter: filter)
}
```

### `LumenCodeSample`

```swift
LumenCodeSample(["notes export --format pdf", "notes sync"], prompt: "$")
```

### `.lumenCodeFont`

```swift
@AppStorage("codeFont") private var font = LumenCodeFont.standard

LumenCodeSample(["make build"])
    .lumenCodeFont(font)
```

### `LumenMinimap`

```swift
let lineLengths = [24, 40, 38, 0, 16, 52, 31, 8]
@State private var viewport = 0.0...0.4

LumenMinimap(lineLengths: lineLengths, viewport: $viewport)
    .frame(height: 200)
```

### `.lumenListingRow`

```swift
VStack(alignment: .leading, spacing: 0) {
    Text("mov  x0, x19")
        .frame(maxWidth: .infinity, alignment: .leading)
        .lumenListingRow(LumenListingRowState(isSelected: true))
    HStack {
        LumenProgramCounterMarker()
        Text("ret")
        Spacer()
    }
    .lumenListingRow(LumenListingRowState(isProgramCounter: true))
}
.font(.body.monospaced())
```

### `LumenBranchLanes`

```swift
let code = ["cbz  x1, done", "add  x0, x0, x1", "done: ret"]
let states = [LumenListingRowState(), LumenListingRowState(isSelected: true),
              LumenListingRowState()]

HStack(spacing: 0) {
    LumenBranchLanes([LumenBranchLane(fromRow: 0, toRow: 2)], rowHeight: 20,
                     rowCount: code.count, rowStates: states)
    VStack(spacing: 0) {
        ForEach(code.indices, id: \.self) { row in
            Text(code[row])
                .frame(maxWidth: .infinity, minHeight: 20, maxHeight: 20, alignment: .leading)
                .lumenListingRow(states[row], drawsLeadingMarks: false)
        }
    }
}
.font(.body.monospaced())
```

### `LumenStringLiteral`

```swift
// The colors need the code pack in your registry: `LumenRegistry(packs: [.core, .code])`.
LumenStringLiteral("\"%d files copied\\n\"")
```

### `LumenStringRow`

```swift
let strings = ["Could not open %s\\n", "/usr/share/dict/words"]
@State private var selected = 0

VStack(spacing: 2) {
    ForEach(strings.indices, id: \.self) { index in
        LumenStringRow(strings[index], address: 0x1000 + UInt64(index * 32),
                       section: "__cstring", isSelected: index == selected)
            .onTapGesture { selected = index }
    }
}
```

### `LumenGraphNode`

```swift
LumenGraphNode("Block 2", detail: "0x1000–0x101c", count: 8, state: .selected)
    .frame(width: 170, height: 62)
```

### `LumenGraphEdgeBadge`

```swift
@State private var isSelected = false

LumenGraphEdgeBadge(.taken, isSelected: isSelected, onSelect: { isSelected.toggle() })
```

### `LumenStackFrameList`

```swift
let frames = [
    LumenStackFrame(index: 0, function: "total(_:)", address: 0x1f50, location: "Cart.swift:42"),
    LumenStackFrame(index: 1, function: "start", address: 0x2a10, isSystem: true)
]
@State private var selection: Int? = 0

ScrollView {
    LumenStackFrameList(frames, selection: $selection)
}
```

### `LumenVariableTree`

```swift
let locals = [
    LumenVariable(id: "order", name: "order", type: "Order", value: "2 items",
                  disclosure: .expanded),
    LumenVariable(id: "order.total", depth: 1, name: "total", type: "Int", value: "42",
                  changed: true)
]

ScrollView {
    LumenVariableTree([LumenVariableSection("Locals", variables: locals)],
                      onToggle: { toggle($0) })
}
```

### `LumenVariableRow`

```swift
LumenVariableRow(LumenVariable(id: "count", name: "count", type: "Int", value: "42"))
```

### `LumenConsole`

```swift
@State private var lines = [LumenConsoleLine(.stop, "Stopped at breakpoint 1")]
@State private var input = ""

LumenConsole(lines: lines, input: $input) { command in
    lines.append(LumenConsoleLine(.command, command))
}
```

### `LumenBreakpointRow`

```swift
@State private var isEnabled = true

LumenBreakpointRow(isEnabled: $isEnabled, locator: "total(_:)", scope: "Cart.swift:42",
                   status: isEnabled ? "Armed" : "Off",
                   tone: isEnabled ? .statusSuccess : .fgTertiary, hits: 3,
                   onDelete: { deleteBreakpoint() })
```

### `LumenBreakpointMarker`

```swift
@State private var isOn = true

LumenBreakpointMarker(isOn: $isOn, label: "Cart.swift line 42")
```

### `LumenWatchList`

```swift
@State private var watches = [LumenWatch(id: "w1", expression: "items.count", value: "2")]
@State private var newExpression = ""

LumenWatchList(watches, newExpression: $newExpression, onEvaluate: { evaluate() },
               onAdd: { watches.append(LumenWatch(id: UUID().uuidString, expression: $0)) },
               onRemove: { id in watches.removeAll { $0.id == id } })
```

### `LumenCommandField`

```swift
@State private var expression = "items.count"

VStack(alignment: .leading) {
    LumenCommandField("expr",
                      parts: [LumenCommandPart($expression, prompt: "Expression")],
                      actionTitle: "Evaluate", onRun: { evaluate() })
    LumenEvaluationResult("2", type: "Int")
}
```

### `LumenRegisterGrid`

```swift
let registers = [
    LumenRegister("x0", value: "0x0000000000000001", changed: true),
    LumenRegister("sp", value: "0x000000016fdff280", role: "stack")
]

LumenRegisterGrid(registers, onSelect: { edit($0) })
```

### `LumenHexDump`

```swift
let bytes = Array("Hello, world!".utf8)
@State private var selection: Range<Int>?

ScrollView {
    LumenHexDump(bytes, baseAddress: 0x1000, selection: $selection)
}
```

### `LumenComparisonHeader`

```swift
@State private var other = "Yesterday"

LumenComparisonHeader(
    leading: LumenComparisonSide("Current Version", tone: .hueBlue),
    trailing: LumenComparisonSide(other, tone: .hueOrange, choices: [
        LumenBarAction("Yesterday") { other = "Yesterday" },
        LumenBarAction("Last Week") { other = "Last Week" }
    ]))
```

### `LumenDiffNavigator`

```swift
@State private var change = 1
@State private var ignoresWhitespace = false

LumenDiffNavigator(status: "\(change) of 5", ignoresWhitespace: $ignoresWhitespace,
                   onPrevious: { change = max(1, change - 1) },
                   onNext: { change = min(5, change + 1) })
```

### `LumenHistoryRow`

```swift
@State private var selected = "4be21c0"

VStack(spacing: 0) {
    LumenHistoryRow(message: "Add shipping notes", hash: "4be21c0",
                    refs: [("main", .branch)], time: "2 h", author: "Robin",
                    isFirst: true, isSelected: selected == "4be21c0")
        .onTapGesture { selected = "4be21c0" }
    LumenHistoryRow(message: "Start the order list", hash: "91d07aa", time: "1 d",
                    author: "Sam", isLast: true, isSelected: selected == "91d07aa")
        .onTapGesture { selected = "91d07aa" }
}
```

### `LumenCommitComposer`

```swift
@State private var message = ""
@State private var amends = false

LumenCommitComposer(message: $message, amends: $amends, author: "Robin",
                    onCommit: { commit(message, amending: amends) })
```

### `LumenRefPill`

```swift
HStack {
    LumenRefPill("main", kind: .branch)
    LumenRefPill("v1.2", kind: .tag)
}
```

### `LumenAvatar`

```swift
LumenAvatar("Robin", size: 22)
```

### `.lumenPaletteRoot`

```swift
LibraryContent()
    .lumenPaletteRoot()
```

### `.lumen`

```swift
Text("Last synced today")
    .foregroundStyle(.lumen(.fgSecondary))
    .padding()
    .background(.lumen(.bgCanvas))
```

### `.lumenRoot`

```swift
LibraryContent()
    .lumenRoot(tint: LumenColor(hex: "#0A7D8C"), appearance: .system)
```

### `LumenThemeGallery`

```swift
ScrollView {
    LumenThemeGallery()
        .padding()
}
```

### `.lumenDensityRoot`

```swift
LibraryContent()
    .lumenPaletteRoot()
    .lumenDensityRoot()
```

### `.lumenTextScale`

```swift
@AppStorage("textScale") private var textScale = 1.0

LibraryContent()
    .lumenTextScale(textScale)
    .lumenPaletteRoot()
```

### `.lumenMetrics`

```swift
private var metrics: LumenMetrics {
    var metrics = LumenMetrics.standard
    metrics.radius = .uniform(4)
    return metrics
}

LibraryContent()
    .lumenMetrics(metrics)
    .lumenPaletteRoot()
```

### `.lumenSurface`

```swift
// Your pack lists the surface: `LumenPack(id: "notes", surfaces: [LumenSurface("editor")])`.
// Inside, color with `@Environment(\.lumenPalette)`; `.lumen(_:)` reads the window's theme.
EditorContent()
    .lumenSurface(LumenSurface("editor"), ownsEveryColor: true)
```

### `.lumenEnvironmentDensityRoot`

```swift
var documentStore = LumenThemeStore.active

LibraryContent()
    .lumenEnvironmentDensityRoot()
    .lumenPaletteRoot(store: documentStore)
```

### `LumenThemeEditor`

```swift
@State private var isEditing = false

Button("Customize Theme…") { isEditing = true }
    .sheet(isPresented: $isEditing) {
        LumenThemeEditor(basedOn: LumenThemes.standard)
    }
```

### `.lumenThemeEditorInspectorWidth`

```swift
LumenThemeEditor(basedOn: LumenThemes.standard)
    .lumenThemeEditorInspectorWidth(min: 240, ideal: 300, max: 420)
```

### `LumenThemeCard`

```swift
@State private var chosenID = LumenThemes.standard.id

HStack(alignment: .top) {
    ForEach([LumenThemes.standard, LumenThemes.midnight]) { theme in
        LumenThemeCard(theme: theme, registry: .core,
                       appearance: LumenAppearance(isDark: theme.id == LumenThemes.midnightID),
                       isSelected: theme.id == chosenID) { chosenID = theme.id }
            .frame(width: 220)
    }
}
```

### `LumenThemeMiniature`

```swift
LumenThemeMiniature(theme: LumenThemes.midnight, registry: .core,
                    appearance: LumenAppearance(isDark: true))
    .frame(width: 200)
```

### `LumenShowcase`

```swift
LumenShowcase()
    .frame(width: 620, height: 360)
    .lumenPaletteRoot(windowChrome: false)
```

### `.lumenCard`

```swift
VStack(alignment: .leading) {
    Text("Order 1042").font(.headline)
    Text("3 items, ready to ship")
}
.lumenCard()
```

### `.lumenAnimation`

```swift
@State private var isPlaying = false

Button(isPlaying ? "Pause" : "Play") { isPlaying.toggle() }
    .opacity(isPlaying ? 1 : 0.6)
    .lumenAnimation(.control, value: isPlaying)
```

### `.lumenTransition`

```swift
@State private var showsDetails = false

VStack {
    Button("Details") { showsDetails.toggle() }
    if showsDetails {
        Text("Taken in June, 4 MB")
            .lumenTransition(.disclosure)
    }
}
.lumenAnimation(.disclosure, value: showsDetails)
```

### `.lumenElevation`

```swift
Text("2 uploads left")
    .padding()
    .background(.lumen(.panelGroup), in: RoundedRectangle(cornerRadius: 10))
    .lumenElevation(.popover)
```

### `.lumenRaisedGround`

```swift
LumenProgressBar(0.6)
    .padding()
    .lumenRaisedGround()
    .background(.lumen(.panelGroup))
```

### `.lumenAmbientWash`

```swift
LibraryContent()
    .lumenAmbientWash(.rising)
```

### `.lumenGlow`

```swift
LumenIconTile("music.note", hue: .huePink, size: 64)
    .lumenGlow(.hero, color: .lumen(.huePink))
    .padding(32)
```

### `.lumenTileBacklight`

```swift
HStack {
    LumenIconTile("photo", hue: .hueBlue, size: 28, label: "Photos")
    LumenIconTile("film", hue: .hueViolet, size: 28, label: "Videos")
}
.padding(12)
.lumenTileBacklight()
```

### `.lumenBacklightContainer`

```swift
HStack {
    LumenIconTile("tray", hue: .hueOrange, size: 28, label: "Inbox")
    LumenIconTile("archivebox", hue: .hueTeal, size: 28, label: "Archive")
}
.padding(12)
.lumenTileBacklight()
.lumenBacklightContainer("Mailbox strip")
```

### `.lumenBacklightExtent`

```swift
Ellipse()
    .fill(.lumen(.hueBlue).opacity(0.3))
    .frame(width: 60, height: 20)
    .lumenBacklightExtent(blur: 6)
    .blur(radius: 6)
    .frame(width: 120, height: 60)
    .lumenBacklightContainer("Player strip")
```

### `.lumenWrapsWithoutTruncating`

```swift
Text("These photos are still uploading. Keep the app open until they finish.")
    .lumenWrapsWithoutTruncating()
```

### `.lumenNeverTruncates`

```swift
Text("Recently Deleted")
    .font(.headline)
    .lineLimit(1)
    .lumenNeverTruncates("Recently Deleted")
```

### `.lumenFixedContainer`

```swift
VStack(alignment: .leading) {
    Text("Weekend Mix").font(.headline)
    Text("18 songs")
}
.lumenFixedContainer("Playlist card")
.frame(width: 200, height: 80)
```

### `.lumenReportsVisibleText`

```swift
let name = "Holiday photos from the coast, part 2.zip"

Text(name)
    .font(.system(size: 12))
    .lineLimit(1)
    .truncationMode(.middle)
    .lumenReportsVisibleText(name, column: "Files.Name", font: .systemFont(ofSize: 12),
                             truncation: .middle)
```

### `.lumenFixedTextSize`

```swift
Text("A4")
    .font(.system(size: 9))
    .lumenFixedTextSize()
```

### `.lumenRendersOffscreen`

```swift
@State private var query = ""

LumenFilterField(text: $query, prompt: "Filter notes")
    .lumenRendersOffscreen()
```
