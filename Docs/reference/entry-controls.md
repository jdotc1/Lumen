# Entry controls

`LumenDateField(selection:in:style:)` and `LumenTimeField(selection:in:style:)` bind to a `Date`.
The optional closed range constrains the complete date, including the day for a time field.
The default `.stepper` uses a borderless, background-free AppKit `NSDatePicker` in `.textField`
style beside the same arrow buttons as `LumenNumberField`. Its font resolves the actual Lumen body
font (including monospaced digits and text scale) through `Font.resolve(in:).ctFont`. Text uses the
palette; Lumen alone fades disabled editors, whose editing and focus are blocked separately.
The arrows step a calendar day for dates or a minute for times, clamped to the optional range.
AppKit exposes no public selected-component API. The environment calendar, locale and time zone
are preserved. `.graphicalPopover` shows SwiftUI's graphical picker inside `LumenPopoverContent`.
Both styles use the number field's chrome, focus border and resolved control height.

`LumenStepper(value:in:step:formatter:)` binds to a `Double`. Its positive finite step moves the
value and clamps at the closed range's ends. A formatter closure supplies the displayed string.
Pair it with `LumenNumberField` in `LumenFormRow` using the same binding. Invalid steps do not write.

`LumenTokenField(tokens:prompt:suggestions:)` binds to `[String]`. Return commits the input; commas
commit completed tokens while preserving the unfinished suffix. Leaving the field commits too. Whitespace is trimmed and blanks
and exact duplicates are ignored. The remove button deletes its chip; backspace in an empty input
removes the last chip. Matching suggestions appear below the field while it has focus.

Under PRINCIPLES §10, date/time and stepper controls use the one-line control height and body type.
Tokens use the shared chip tokens, small radius, caption-emphasized type and chip padding;
`LumenFlowLayout` wraps the chips. Filled chips use the filled-accent foreground/background family.
Text scale resolves through `lumenMetrics`. Date, time and stepper controls keep the same height as
`LumenNumberField` at every density. The token field is taller, because it pads its chips and input.

`LumenSegmentedControl(selection:options:labelStyle:title:systemImage:)` binds a hashable value.
Use `.text`, `.glyph`, or `.glyphAndText`; a missing glyph retains the title. It falls back to a
menu when the segments cannot fit. As PRINCIPLES §10 says for tabs and segmented pickers, the
selection is the shared rounded tab plate in a recessed well, matching
`LumenModeSwitcher(style: .pill)` rather than its mode-tile plate.

## Token field layout

Token-field padding follows density: compact reduces vertical field padding by 2 pt and chip padding
to 1 pt; comfortable adds 2 pt to both. One-line controls keep the shared 24 pt minimum (grown with
text scale), matching the number field. The field fills its proposed width with leading alignment.
Chips wrap to new lines as whole chips; a chip wider than the field wraps its label. The input asks for
120 pt at standard type, more with larger text or a longer entry or prompt, and moves to the next line
when that doesn't fit beside the chips.

## Date ranges

`LumenDateRangeField(selection:in:)` binds to a `Range<Date>` of whole days, half open: from the start
of the first day up to, not including, the start of the day after the last. So `contains` is right for
any time on the last day.

```swift
@State private var week = monday..<nextMonday   // Monday through Sunday

LumenDateRangeField(selection: $week)
let shown = entries.filter { week.contains($0.date) }
```

One field well holds the first day, the last day and a calendar button; where that doesn't fit on a
line, the two days take two lines. The button opens a month in a popover: click the first day, then
the last, in either order. The value changes with the second click, and closing after one changes
nothing.

- A typed day is written at once. One that passes the other end takes that end along, so the range is that one
  day; typing back before it, without leaving that part of the field, brings the other end back.
- The optional closed range of limits allows every day from that of its lower bound to that of its
  upper bound, whatever their times. Days outside are disabled, and what is written is held inside.
- Reading never writes: a value that isn't on day starts, or lies outside the limits, is shown and
  left until it is edited. The last day shown is the one holding the instant before the upper bound.
- Days are counted with the environment's calendar, time zone and locale, so a day with a clock change
  stays one day, and the first weekday and the names are the calendar's.
