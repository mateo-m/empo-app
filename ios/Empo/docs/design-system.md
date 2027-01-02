---
title: Design rules
description: The colors, type, spacing, materials, motion, and voice that the Empo app uses, written down so the app, the docs site, and the landing page match.
---

The tokens live in `ios/Empo/src/Design/Theme.swift`. The components live in the same
folder. This page records the rules the code encodes, so a new screen, a web page, or a
mockup can follow them without a read of the Swift.

## Brand

- **The mark** is a pixel sailboat, white on orange. The name comes from _emporos_, a
  traveler on someone else's ship. The mark is the app icon, the splash logo, the settings
  header, and the empty-state illustration. It is never recolored except to white or to the
  brand orange on a neutral surface.
- **The wordmark** is the word "Empo" in the system rounded face, bold, 40 pt on the splash
  and 28 pt in the settings header. Nothing else uses a display size.
- **The pattern** is a tile of six random 16 px pixel icons (circle, square, diamond, heart,
  star, plus, cube, sphere), white at 8% over the brand orange, scaled 5x, rotated -15
  degrees, and panned slowly. It appears on the splash and on the disclaimer. The app icon
  uses a halftone dot grid with the same intent.
- **Pixels are the motif.** The mark, the pattern, and the icon are all hard-edged pixel
  art. Rendering uses nearest-neighbor. Everything else in the interface is smooth system
  material. The contrast is the identity: pixel art content inside a modern iOS shell.

## Color

The app follows a 60-30-10 split. Sixty percent is the system neutral (backgrounds and
text). Thirty percent is warm tinted surfaces. Ten percent is the brand orange on the
actions and the active states.

| Token         | Light       | Dark        | Use                                            |
| ------------- | ----------- | ----------- | ---------------------------------------------- |
| `brand`       | `#FA8F29`   | `#FA8F29`   | Primary buttons, toggles, links, selected state |
| `surface`     | `#FFF7ED`   | `#29211A`   | Warm tinted cards and supporting surfaces       |
| `destructive` | `#E63D33`   | `#FF6159`   | Delete and other irreversible actions           |
| `success`     | `#33B859`   | `#59E680`   | Confirmed, done, recovered                      |
| `warning`     | `#E6B31A`   | `#FFD159`   | Needs attention, not broken                     |

Rules:

- The brand orange is a fixed RGB value. The system orange drifts yellow on inverted sheets.
- Text on brand orange is white. Secondary text on brand orange is white at 85% to 90%.
- Text over artwork is white with a text shadow, over a dark material scrim. The scrim is
  pinned to the dark scheme, so it stays dark in light mode.
- The player (toolbar, D-pad, buttons) pins the glass material to its dark variant. The game
  decides the backdrop, so the controls cannot depend on the system scheme.
- The docs site uses the same orange as an OKLCH value in `blume.config.ts`, with a medium radius.

Opacity tokens, for foreground content over images or glass:

| Token        | Value | Use                                   |
| ------------ | ----- | ------------------------------------- |
| `textMuted`  | 0.7   | Secondary text and icons over images  |
| `border`     | 0.2   | Hairline rims and dividers            |
| `disabled`   | 0.4   | A disabled glass control              |
| `brandTintBackground` | 0.1 | Brand tint behind a secondary control |

Scrims that dim what is behind them: 0.3 light, 0.5 medium (a modal), 0.6 heavy.

## Type

- Use the system text styles first (`body`, `headline`, `caption`) so Dynamic Type works.
- The rounded design appears only on the wordmark, the settings header, and the disclaimer.
  It signals "Empo speaks" as opposed to "the system speaks".
- Monospaced appears only in the diagnostics overlay (13 pt medium rows, 14 pt bold title,
  17 pt bold FPS).
- Card titles are `caption` semibold, two lines maximum, with a 0.75 minimum scale. The
  engine name under the title is `caption2` at 70% opacity.
- Sheet titles are `title2` bold under a 48 pt brand-tinted symbol. Sheet body text is
  `subheadline` secondary. Fine print is `footnote` secondary.
- A small button label is `footnote` semibold.

## Spacing and shape

A 4-point grid. Pick by role, not by number.

| Token  | Points | Role                                    |
| ------ | ------ | --------------------------------------- |
| `xxs`  | 2      | Hairline gaps                           |
| `xs`   | 4      | Inline icon gaps, chip vertical padding |
| `sm`   | 6      | Inner padding of a small control        |
| `md`   | 8      | Inner padding of a card or a button     |
| `lg`   | 12     | Grid gutters, row spacing               |
| `xl`   | 16     | Section padding, screen-edge margin     |
| `_2xl` | 20     | Large button horizontal padding         |
| `_3xl` | 32     | Section breaks                          |
| `_4xl` | 40     | Empty state to primary action           |

Corner radii:

| Token   | Points | Use                                      |
| ------- | ------ | ---------------------------------------- |
| `xs`    | 4      | Inline badges                            |
| `sm`    | 8      | List artwork thumbnails                  |
| `md`    | 12     | Cards, sheet cards, grid artwork         |
| `lg`    | 16     | Hero card                                |
| `xl`    | 24     | Outer containers                         |
| `sheet` | 56     | The modal sheet panel only               |

Buttons, chips, and icon buttons are capsules or circles, never rounded rectangles.

Sizes:

- The minimum tap target is 44 pt. A 32 pt or 38 pt icon button extends its hit shape to 44.
- Toolbar and icon buttons are 32, 38, or 44 pt. The symbol is 42% of the frame.
- List artwork is 48 pt. Info artwork is 80 pt.
- Row icons are 24 pt. Placeholder icons are 36 pt. Empty-state icons are 48 pt.

## Materials and elevation

- Every control is Liquid Glass on iOS 26 and macOS 26, and a thin material with a hairline
  before that (`glass(_:in:)`). Primary is glass with a full brand tint and white text.
  Secondary is glass with a 10% brand tint and brand text. Outline is plain glass with a
  quaternary hairline. Chips are glass with a 30% black scrim and white `caption2` text.
- Cards carry a two-layer shadow: a tight 1 pt layer at 5% to define the edge, and a 6 pt
  layer at 12% for elevation. Flatten the card first, or each layer draws once per child.
- Floating elements use an 8 pt shadow at 25%. Small icons over artwork use a 3 pt shadow
  at 50%. Text over artwork uses a 3 pt shadow at 70%.
- Bottom sheets sit on one opaque grouped surface. A sheet that floats over a running game
  uses the translucent material instead, so the game stays visible. See [Sheets](#sheets).

## Motion

Springs with no bounce, except where the element is meant to feel playful.

| Preset         | Curve                                  | Use                                        |
| -------------- | -------------------------------------- | ------------------------------------------ |
| `instant`      | ease-out 80 ms                         | D-pad arm highlight, slider snap           |
| `snappy`       | spring 180 ms, bounce 0                | Press, toggle, small state change          |
| `controlPress` | spring, response 0.2, damping 0.7      | Action button and D-pad press              |
| `bouncy`       | spring 250 ms, bounce 0.15             | Import button arc, hint banner entrance    |
| `standard`     | spring 300 ms, bounce 0                | List changes, layout shifts, navigation    |
| `gentle`       | spring 350 ms, bounce 0                | Background changes, slow reveals           |
| `slow`         | spring 500 ms, bounce 0                | Loading reveals, large layout shifts       |
| `emphasize`    | spring 800 ms, bounce 0                | Loading handoffs                           |
| `float`        | ease-in-out 2.4 s, repeat, autoreverse | Idle drift of the empty-state mark, ±3 pt  |
| `spinner`      | linear 1 s, repeat                     | The import ring                            |

Rules:

- A pressed control scales to 0.95. Cards and buttons use the same number.
- An element enters with opacity 0 to 1, a 12 pt rise, and often a blur from 6 to 10 pt
  down to 0. An element exits with the reverse: scale to 0.8, fade, and blur.
- A list reveals in a cascade. Items stagger by 40 ms, up to the 19th item. Later items
  appear together with it, so no row waits for a whole library. Sparse controls stagger
  by 60 ms after a 150 ms delay so the layout settles first.
- The empty state reveals icon, title, and subtitle 100 ms apart, then starts to float.
- The player toolbar dims to 30% after 3 s without a touch and returns to full on any touch.
- The splash exits with a blur to 10 pt, a scale to 0.8, and a fade. The disclaimer slides
  into the place the logo left.
- Pause shows a frozen frame of the game and animates that frame, because the SDL window
  cannot animate with SwiftUI. See [Pause and resume](pause-resume.md).

## Haptics

- Every button press fires a light impact when interface haptics are on.
- A larger state change fires a medium impact. A completed task fires the success
  notification.
- The on-screen game controls fire a light impact on engage, behind a separate setting, so
  a player can keep interface haptics and drop the buzz during play.

## Sheets

Build a sheet from the parts in `ios/Empo/src/Design/Sheet.swift`. Examples to copy:
`SaveRecoverySheet`, `ImageSourceSheet`, `WhatsNewSheet`, the build info sheet in
`SettingsView`, and `PlayerMoreSheet` for a sheet over a running game.

```swift
StandardSheet(title: "Saves recovered", emblem: "checkmark.seal") {
    SheetBodyText("What happened and why.")
    SheetCard { /* rows, with SheetRowSeparator between them */ }
    SheetFootnote("The fine print.")
} footer: {
    SheetPrimaryButton("Done") { dismiss() }
}
```

`StandardSheet` sets the surface, the title, the height, the brand tint and the optional
toolbar action. The sheet author sets the content, the alignment in rows, the tap targets
and the haptics. A sheet over a running game passes `surface: .material`.

### When to use a sheet

- Use a sheet when the user reads, chooses or acts on structured content: option lists,
  summaries, actions for each item.
- Use a dialog for one question, a warning or a notice. See Dialogs below.

### Surface

- The whole sheet is one surface. Do not paint `systemGroupedBackground` on the content
  stack only. It stops at the content bounds, and a second tone shows when the user pulls
  the sheet up. `StandardSheet` paints the surface with `presentationBackground`.
- A `List` or `Form` sheet (`LibrarySortSheet`, `GameSettingsView`) sets its own surface.
- Cards in a sheet use `secondarySystemGroupedBackground` with `Radius.md` (`SheetCard`).
- A sheet over a running game keeps the system translucent material, so the game stays
  visible. Do not paint it.

### Height

- `StandardSheet` fits its content. When the content is taller than the screen, only the
  content scrolls: the title block stays at the top and the `footer` stays at the bottom.
  When the title block and the footer take more than half of the sheet (large text on a
  short screen), they scroll with the content.
  The content fades out at an edge as far as it runs past that edge, up to 24 pt. When the
  user pulls past the detent, the content stays at the top and the footer at the bottom. A sheet that does
  not use `StandardSheet` uses the `intrinsicSheetContent` and `intrinsicSheetDetent`
  modifiers in `IntrinsicSheet.swift`.
- A sheet with long content (settings, game info) uses the standard detents.
- The drag indicator is always visible.

### Layout

From top to bottom. Each part is optional, except the action.

1. **Title.** Use one of two shapes. Do not mix them.
   - No emblem: an inline navigation bar title (image sources, build info).
   - An emblem: the title and the 48 pt brand-tinted symbol are one centered block at the
     top of the content. Pass `emblem:` to `StandardSheet`.
2. **Body text.** `subheadline` secondary, aligned to the leading edge. Only the title
   block is centered.
3. **Card.** Rows aligned to the leading edge: a 44 pt thumbnail (`Radius.sm`), a text
   column, then a trailing action (`SecondaryButtonStyle(size: .sm)`). The divider between
   rows starts after the thumbnail (`Spacing.lg + 44 + Spacing.lg`).
4. **Footer.** `footnote` secondary, aligned to the leading edge.
5. **Primary action.** One full-width button at the bottom (`SheetPrimaryButton`), in the
   `footer` of `StandardSheet`. A
   secondary action, such as a link, goes under it as centered `subheadline` brand text
   with a 44 pt tap target (`WhatsNewSheet`). A
   button is red (`SheetDestructiveButton`) only when a tap on it deletes or closes
   something for good. A row that only opens that question goes in its own card. A
   picker with steps can confirm from the toolbar (`ImportRootPickerSheet`).

### Tap targets

- Everything that the user can tap is 44 pt tall or more. The keys of the controller
  keyboard are 36 pt in landscape, where five rows must fit without scrolling.
- When a row has one action, the whole row is the button. The trailing chevron, link or
  checkmark is only decoration.

### Metrics

- Outer padding: `Spacing.xl` on all sides, but `Spacing.sm` above the home indicator,
  whose safe area already adds space. A floating iPad sheet has no such area.
- Between parts: `Spacing.xl`.
- In a text column: `Spacing.xxs` to `Spacing.md`.
- Row padding: `Spacing.lg` horizontal, `Spacing.md` vertical.

### Behavior

- A rare sheet can have more motion. A sheet the user opens often (sort, image sources)
  uses only the system transition.
- The system sheet controls the drag. Do not change it.
- The corner icon stays at the top trailing corner. It is close on the first step and back
  on a later step, and the symbol changes in place.
- A sheet that shows a rare good result can play `Haptics.success()` one time when it
  opens.
- A sheet that shows one time (save recovery, duplicate games, What's new) waits until the
  splash screen is gone.
- A sheet that shows one time counts any dismissal, button or swipe, as read. Get
  `isPresented` from the pending state, and clear that state in the setter of the binding.
- A sheet keeps its loading, state and dismissal in its own `ViewModifier`
  (`SaveRecoveryPresentation`). The view that shows it adds one modifier line.

### Steps

A sheet with a follow-up question shows it as a step: the same sheet with new content.
Examples to copy: `PlayerMoreSheet` (Quit), `AttachGameSheet`, `ResumeQuestionSheet`.

- A question that belongs to a sheet is a step of that sheet. Do not open a dialog or a
  second sheet over it. A failure notice is the exception, because it is not part of the
  flow.
- Each step has a different height from the step before it, so the user sees that the
  content changed. When two steps have the same height, change the content.
- A step moves in the direction of the flow. Put `.sheetStep(.first)` on the first step
  and `.sheetStep(.later)` on the steps after it. Animate the change with
  `Motion.gentle`.
- A step ignores touches and the controller until its animation ends. `.sheetStep` does
  this, so a double tap on "Quit" cannot also answer the question that follows.
- Back, and B on a controller, go to the step before. They do not close the sheet.

## Dialogs

A dialog is a short sheet: a title, one or two lines of why, and the answers. Empo has no
system alerts, because a controller cannot press them and they do not look like Empo.
SwiftLint refuses `.alert`, `.confirmationDialog` and `NSAlert`. Build a dialog with
`EmpoDialog` in `ios/Empo/src/Design/Dialog.swift`:

```swift
.empoDialog(item: $gameToDelete) { game in
    EmpoDialog("Delete this game?", emblem: "trash", message: Text("Its saves stay.")) {
        Button("Cancel", role: .cancel) {}
        Button("Delete", role: .destructive) { delete(game) }
    }
}
```

### When to use a dialog

- Use a dialog for a yes or no question, a warning before an action, or a notice of a
  failure.
- Use a sheet for a list, three or more choices, or text entry.
- Do not ask when the user can undo the action.
- On the Mac, a question of the app itself, such as quit, can come while no window is open.
  Call `runModal()` on the dialog. It opens in a window of its own and returns after the
  answer.

### Answers

- One question has one Cancel and one action. A notice has one answer, "Got it".
- Write Cancel first and the action last. They sit side by side in equal widths, with the
  action on the trailing side. Long labels and large text stack them, with the action on
  top.
- The action repeats the verb of the title: "Delete this game?" and "Delete". It is never
  "OK" or "Yes".
- The role sets the color. The action is brand orange. It is red (`role: .destructive`)
  only when it deletes or closes something that the user cannot get back.
- When a second answer also goes ahead, such as "Share report", give it
  `.secondDialogAnswer()`. A dialog has one filled button.
- A dialog has no corner icon. Its answers are the way out.

### Text

- The title is the question or the result, in sentence case. A question ends with a
  question mark. A result has no period.
- The message says what happens, then what stays or what the user can do. It does not
  repeat the title.
- Give the emblem the symbol of the action (`trash`, `arrow.counterclockwise`), or
  `exclamationmark.triangle` for a failure.

### Behavior

- Cancel, a swipe down, B and Esc are the same: the dialog closes and nothing runs. Work that a
  cancel must do goes in the setter of the binding.
- On a keyboard, Return takes the action, but never a destructive one. In a notice, Esc
  also takes "Got it".
- An answer runs after the dialog is gone, so it can open a sheet or push a page.
- A dialog that comes up while a sheet is open waits until that sheet closes. Set
  `replacesSheet` only when a stopped game waits for the answer. The dialog then takes the
  place of the sheet.
- A dialog opens and closes with the system transition and nothing more. The user sees it
  often.
- A destructive answer fires a medium impact. No dialog plays the success haptic.
- Over a running game, a dialog uses the translucent material. On the Mac it is a window
  of its own, with the same surface as elsewhere.

### Controller

- The first focus is the action, so A goes ahead. In a destructive dialog it is Cancel, so
  a stray A does no harm. In a step that confirms something destructive it is Back.
- A does nothing until the dialog is open, so a held A cannot answer it.
- After the dialog closes, the focus goes back to the control that opened it.

## Controller

Some people use Empo with a controller alone, so each control must take the controller
focus. The engine is in `ios/Empo/src/Design/ControllerFocus`.

- A ring shows the focused control, from the first controller press to the next touch. It has
  the shape and the color of the control, and it slides and changes both on the way to the
  next one.
- The ring of a game has the main color of its cover. `CoverColor` makes the color lighter or
  darker where the page would hide it. A cover with no clear color gets an orange ring.
- The ring of a tinted button has the tint, and the ring of a destructive control is red. Each
  other control has an orange ring. Use `.controllerFocusRingColor(.white)` on an orange
  surface.
- An orange ring is `Color.focusRing`, not `Color.brand`. It is darker on a light page. Each
  ring color needs a contrast of 3 to 1 or more with the page.
- A presses, B goes back or ends a selection, and Y opens the actions that a touch finds
  with a long press.
- The ring has a small Y only when the control has more actions. The glyph follows the
  controller, so it is a triangle on a PlayStation controller.
- iOS's keyboard takes no controller input. Give each text field `.controllerKeyboard`, so
  A opens Empo's own. Use `SearchField` and not `.searchable`, because a controller cannot
  focus a field that UIKit draws.
- The keyboard changes the text with each key, and the text stays when it closes, as with
  the iOS keyboard. The screen under it does not open the iOS keyboard on its own while a
  controller is in use. When it is already open, the first press closes it and puts the focus
  on its field.
- Give a long press menu to a control with `.empoContextMenu`, which adds Y.
- In a list, the ring fills the whole row, and the Y sits at the right edge. Only the corners
  that the row shares with its card are round. A card that is not a system list needs
  `.controllerFocusCard(cornerRadius:)` on the container of its rows.
- The ring has the same gap to the content on all sides, and it covers no text. Set the gap
  with `.controllerFocusRingOutset`.
- Give the first focus of a screen or a list to its selected option with
  `.controllerFocusPriority(.first)`. The library starts on a game, or on Import game when it
  is empty.
- Left and right stay in their row, and a toolbar is a row of its own. Up and down stay in
  their list when another list is next to it. A move to the side into a list goes to its
  selected option.
- The focus stays on a control that is off while it works. When a row goes away, the focus
  goes to a row near it.
- The system's own screens take no controller input, so B closes a share screen or a file
  window. Under a permission prompt or a web sign-in, the controller does nothing.

On the Mac, the engine and the rules are the same. These points differ:

- A mouse click, a scroll or a key press hides the ring.
- A controller cannot use the menu bar. Each command of the library that a player needs is also
  in the sheet that Menu opens, or in the Y menu of a game.
- The window of a game has the same commands in the More menu, which View opens. The game
  gets no controller input while that menu or a dialog is open.
- Each sheet is a window of its own, and only the key window takes the controller.
- The title bar cuts off a ring that is outside a toolbar control. Add
  `.controllerFocusRingInside()` there.
- A button inside a row has a ring of its own, and the row has none.

## Voice

The interface text is short. It uses the first person where the author speaks, and it
says what can go wrong.

- A dialog gives the reason and the one action, and nothing else.
- A hint uses the filled lightbulb and one sentence.

Use the same voice on the web. A headline says what Empo does. A warning gives the
condition first, then the instruction.
