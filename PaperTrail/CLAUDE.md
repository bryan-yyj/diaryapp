# Frontend rules: pencil-drawn, doodly diary

The whole app should look like a page drawn in pencil on warm paper. Re-read this before touching any view.

## Look

- **Paper and graphite.** Warm cream paper, soft grain, graphite lines. Colors come only from `Ink` in `Views/Sketch.swift`:
  paper, paperDeep, graphite, pencil (gray), tomato, marigold, sage, blush, plus **lavender / lavenderDeep** (added by the user's decision, from the mockups in `docs/`). Lavender is the soft *wash* color (weekday band, day header, active nav icon, first bubble) and its deeper shade is for pencil lines (underlines, selected-day circle).
- **Themes (user decision):** `Ink` follows the active `Theme` in `Views/Sketch.swift` (Paper, Sage, Dusk), chosen in Settings > Theme. In Sage and Dusk the "lavender" wash becomes soft green and dusty mauve. Every theme is muted and paper-like: nothing bright, no blue, no pure white or black. A new theme is one more `Palette`. Tapping a theme card in the picker **previews it live** across the app; **Keep** commits it, **Cancel** or swiping the sheet away restores the previous theme. Never hard-code a color outside `Ink`/`Theme`, and never store an `Ink` color in a `static let` (it would not follow the theme). A screen that shows `Ink` colors observes `@AppStorage(Theme.storageKey)` and puts `.id(themeKey)` on its content (not on the sheet host) so it rebuilds when the theme changes.
- **Banned:** any other purple, violet, indigo, blue, teal-to-blue gradients, the default iOS blue tint, pure white, pure black, glassmorphism, neon, drop shadows that look like Material cards, stock gradients.
- **Light mode only** (`preferredColorScheme(.light)`). The paper look is the theme.
- **Every border is hand-drawn.** Use `SketchRect`, `SketchCircle`, `SketchBubble`, `SketchLine` and the `.sketchBox(...)` modifier. Never use `RoundedRectangle`/`Capsule` with a clean stroke. Pencil shading is a soft offset fill, not a blur shadow.
- **Seeds are stable.** Pass a fixed `seed` to sketch shapes so they do not re-wobble on every redraw. Wobble should read as a hand, not as noise.
- **Handwriting fonts only:** `Font.hand(...)` (Bradley Hand) for text, `Font.title(...)` (Noteworthy Bold) for titles. Always `relativeTo:` a text style so Dynamic Type works. SF Symbols only where a doodle would be unclear (lock, camera).

## Layout

- **Mockups win on layout** (user decision): `docs/Day Notes_ November Diary Calendar-1.png` and `docs/Cozy sunset journal entry screens-2.png`. Centered screen titles ("New entry"), a bottom "Calendar" pill, and a Save entry bar are allowed. Still no hero sections or tab bars beyond that.
- **One job per screen.** At most one primary action visible. If a screen has more than ~5 pieces of chrome, remove some.
- **Little text.** Short, sentence-case, warm copy as in the mockups ("Tap a date to open its diary", "Need a prompt?"). No jargon, no stats, no badges, no dashboards, no onboarding carousels.
- **Calendar + timeline:** month grid on top; tap a day and its timeline opens below. Timestamps on the left on one pencil line, photo on the right, note under the photo.
- Settings and secondary actions are plain handwritten words, not icon buttons.
- **No big app title** at the top of the home screen. It starts with the month.
- **Bottom navbar** (slim, 66pt with breathing room between the top line and the add button, sits *below* the scrolling content via `safeAreaInset`, never over it): hand-drawn calendar icon on the left (jumps to today), the marigold add circle in the middle, hand-drawn gear on the right (Settings). Icons only, with VoiceOver labels.
- The add button opens a small popup with two choices: **Diary** (straight to the page) and **Take a photo** (camera first). Tapping elsewhere closes it.
- **Shop bubble (user decision):** a small round hand-drawn "Shop" button floats at the bottom right of the home screen, above the bar, and opens the sticker shop.
- Timeline notes show **3 lines**, with an underlined **More** / **Less** to expand in place. Tapping the card itself still opens the entry.
- **Week view (user decision):** tapping a date folds the month to **that week in one line**, and the day's timeline moves up under it. A pencil grabber line with "Show month" under the week (tap, or pull down) hides the timeline and brings the whole month back. While one week shows, the arrows step by week.
- Nothing is selected until the writer taps a date. The day header ("Wednesday, Nov 18 · 2 entries") collapses the timeline.
- **Home doodles (user decision):** with no day selected, `FlightDoodle` sits under the hint: a dotted somersault trail ending in a paper plane, with stars. Decorative only (hidden from VoiceOver, no touches).
- Photos may be held to the page with a washi-tape strip (`Tape`). Paper has grain and crease lines.

## Pictures between the writing (user decisions)

- A page can hold **several pictures**. A new one drops in **where the typing cursor is**: text, picture, text, picture, text (iOS 17 can't read the cursor, so it goes after the writing last touched). If the writer was typing, the keyboard returns under the new picture.
- **Take a photo** and **Choose a photo** in the + menu always add. Each picture has a small x in the editor (hidden while decorating); removing joins the writing around it.
- **Resizing (user decision):** tap a picture to show **four corner handles** (the x moves to the middle); drag any corner to shrink or grow it between 40% and full page width. Width and height change together, so **the shape and crop never change**; it stays centred. Saved with the entry (`PageBlock.scale`). Stickers and tape keep their own page positions.
- Model: `Models/PageContent.swift` (text before the first picture, then picture-and-text blocks), stored in `Entry.layout`; `note` keeps all the writing and `photoFileName` the first picture (timeline). Older entries show their photo above the note.

## Mood faces (user decisions)

- `MoodRow` ("How was it?", five hand-drawn faces, red and sad to yellow and happy) sits **above Save entry** (replaces an earlier popup). It is **hidden while the writer is typing**, and also while decorating and during the tour. Tapping chooses, tapping again takes it back; choosing is optional. The choice is kept in the draft and stored as `Entry.mood` (1 to 5, optional) on save.
- On the calendar the face **covers the whole date** (number and dot). Several entries in a day show their **average**, halves rounding happier. Days with no face keep the number and dot.
- **Locked entries still show their face** on the calendar; opening the entry still needs Face ID.

## Prompt bubbles (user decision: floating, overrides the brief's "keep them still")

- **Take a photo** opens the **camera first**; **Diary** goes straight to the page (`startsWithCamera`). The camera is **AVFoundation** (user decision, for full camera features): `Services/CameraSession.swift` (`CameraModel`) runs the session, `Views/CameraScreen.swift` draws it. A 4:3 preview between paper bands so the photo matches what was seen. Top: "Just write" (left) and **flash** Auto/On/Off (right, only if the camera has flash). On the preview: **tap to focus and meter**, then slide up/down for **brightness**; **pinch to zoom**; **lens buttons** from the phone's real lenses (0.5 / 1 / 2, 3 or 5; a 2× crop stop if there is no zoom lens), the active one showing the exact zoom. Bottom: shutter in the middle, **gallery bottom-left** (system photo picker), **flip bottom-right, always shown** (user decision). Selfies are saved mirrored, as previewed. Photos only, no video.
- After the camera/gallery closes, **hand-drawn bubbles float and drift in the free space below the note box and lock row, above the Save bar** (`FloatingBubbles.swift`), flying in from the left, right or bottom edge. They **never cover the note box**. The area is measured live (`onGeometryChange`), and the number of bubbles fits it (about one per 95pt, 2 to 6). **Bubbles never overlap each other (user decision):** each frame `BubbleSpread` nudges touching bubbles apart, side by side when both fit across, otherwise stacked, and keeps settled ones in the free area. There is **no "Need a prompt?" button**.
- Tap a bubble: it **pops**, becomes the guiding question under the date, the others drift away, the note field is focused, typed words are kept. Tapping the pinned question brings fresh bubbles; the x dismisses it.
- If nothing is picked for **10 seconds**, 2 more bubbles drift in from the edges (max 6 on the page; oldest leave first). **Once the writer starts typing, no new bubbles arrive** (bubbles already there stay until one is popped or Skip is tapped). **Skip** (top-right) clears them for good.
- Prompts come from `Prompts.library` (24 questions); `Prompts.pick` draws a few at random. Add questions there.
- With **Reduce Motion** on, bubbles stay still and just fade in.
- The question is never saved into the note text. Photo-only and text-only entries both save.

## Sticker shop (from `docs/day-notes-sticker-shop-implementation.md`)

- **Tapes per pack (user decision):** three for the S$2.99 packs, two for the S$1.99 pack (goose), three in the free starter sheet. A test enforces this.
- **Shop layout (user decision, replaces "Show collection"):** follows the layout of the reference mock-up in `docs/`, in our paper style, never its colors. Search, a "Take a peek" row of tall cards, tabs (All packs, Yours, To get), a card per pack with a scrolling sticker row, a low row of up to three of its washi tapes under it (user decision), and its button. Tapping a pack opens its page: back and "i" (credit), header card, one wide button, every sticker in a three-column grid; tapped stickers appear on a sample page pinned at the bottom. No invented data (ratings, download counts, "New"/"Hot").
- **Entries are write-once (user decision):** a submitted entry can't be edited or decorated; Delete is still allowed. The editor only makes new entries. **Save entry** first shows `SubmitNoticeView` ("I acknowledge", a "Don't show again" tick above it, "Keep writing" to go back).
- **All five packs ship (user decision, replaces "release individually"):** art is bundled PNGs in `Resources/Stickers` named by asset ID; record provenance in `docs/artwork-sources.md`. The tray shows one pack at a time behind pack tabs.
- **Guided tour (user decision, overrides "no onboarding"):** `CoachMarks.swift` circles one real control at a time (hand-drawn marigold ring). It is **hands-on (user decision)**: the home tour ends with the writer tapping **+** then **Diary**; the editor tour has them tap the wand, add a sticker, pick up washi tape, draw it, tap Done and close the collection, then explains Save (saving is never forced). Every step darkens the screen and lights only what to look at or touch (user decision: no bright, unguided steps); a step may light a second `destination` and draws guides (arrow to a drop box, a dotted line to trace with tape). Hands-on steps wait for a `Tour.Action` and let touches through the lit areas. Mark targets with `.tourSpot(...)`. Settings > About > How it works clears both flags and closes Settings to replay.
- **Settings > About** groups How it works, Restore purchases and Artwork & licenses in lighter (0.65) wording, with no explanation text.
- **Decorate is a hand-drawn magic wand** (`WandButton`, user decision), in the editor top bar; VoiceOver says "Decorate". It slides the sticker collection up from the bottom.
- **Pull-up collection (user decision):** drag the line/grip at the top of `StickerTray` to make it taller; it snaps to three heights (`TrayHeight`), the tallest still leaving the page visible. Stickers are a wrapping grid that scrolls. VoiceOver has "Show more/fewer stickers".
- **One page look (user decision):** writing an entry looks like reading one. `Views/DiaryPage.swift` draws both: lavender date pill, taped photo, note, and a layer of stickers. The editor has no big title; it has Back, the wand, and Save entry. The note is plain handwriting with a pencil line, no box.
- **Free placement (user decision, replaces the shop doc's fixed slots):** a sticker can go **anywhere on the page**. Pull it out of the `StickerTray` and let go; while decorating, drag a placed sticker to move it, tap it to show its remove (x) button. Tapping a tray sticker is the non-drag way. VoiceOver has move and remove actions. Locked stickers open the shop. Stickers are a draft written on **Save entry** (Back discards them). Bubbles stop while decorating.
- Positions are the sticker center in **page widths** from the page's top-left. Keep editor-only controls (pinned question, photo buttons, lock row) **outside** `DiaryPage`, and keep the page's width and photo height (240) the same in editor and detail, or stickers will shift. Outside decorating, stickers pass touches through.
- **Pull out, no hold (user decision):** a sticker drags straight out of the collection on first touch (`PullOut`, a custom gesture, not system drag and drop). It floats just above the finger; letting go back over the collection adds nothing. Because stickers claim drags, the collection scrolls from the gaps and pack names.
- **Bin (user decision):** while any sticker is held, `BinZone` covers the collection with a hand-drawn bin. Letting go there throws it away: a pulled sticker goes back, a page sticker is removed (still a draft until Save entry).
- The **Sticker shop** is opened from the tray (Shop). Purchases stay inside the shop; after buying, **Use stickers** returns to the tray. Restore purchases is in the shop and in Settings. Settings > About > Artwork & licenses lists the credits and each pack's license text.
- StoreKit 2 behind `StoreBackend` (`Services/Store/`). StoreKit is the source of ownership: no account, no server. `StoreManager.start()` runs at launch (listener on `Transaction.updates`, entitlements, prices). `AppStore.sync()` only when Restore is tapped. Unlock only on a *verified* transaction, deliver, then `finish()`. Handling is idempotent. A refund blocks new placements but **never removes stickers already placed**.
- Catalog in `Services/Stickers/StickerCatalog.swift`. Pack IDs, product IDs and sticker asset IDs are stable and never renamed. A new pack: add stickers, art in `StickerArt`, flip `released`, add its product to `StoreKit/DayNotes.storekit` and App Store Connect. Goose behaviour pairs Duckhive poses with original captions.
- **Washi tape (from the drag-to-place spec, user request):** packs carry `tapes` (`TapeDesign`, ID `tape.<pack>.<name>`), tiles in `Resources/Tapes` made by `tools/make-tapes.swift`. In the tray, tap a tape to enter placement mode (`TapeBar`: Undo, Done; page scrolling is off): the first touch anchors one end, the other follows the finger, lift to place (12pt minimum). `TapeLayer` sits under stickers, clips to the page, and tiles the pattern at one fixed scale. Saved as `TapePlacement` (entry ID, asset ID, start/end in page widths, order) on Save entry.
- Placements are `StickerPlacement` rows (entry ID, asset ID, x, y). Removing or moving never needs ownership; adding does. Deleting an entry deletes its placements.
- Prices always come from StoreKit (`displayPrice`), never hard-coded. Previews work offline.
- Tests live in `PaperTrailTests/` (`xcodebuild ... test`). Keep adding a test for each store or placement rule.

## Writing page (user decisions)

- The editor is **full screen**: Back, Skip (bubbles), and Done (hides keyboard) on top; the bottom bar is **+** (left), **Save entry**, **wand** (right). No star there (it read as a favorite button).
- Take/choose/remove photo, **Lock this entry** and "Throw this page away" live in the **+** menu, not on the page. A lock icon on top shows when locking is on.
- The note has a roomy writing space (12 lines; 4 only while bubbles float). Tapping into it sends the bubbles away and scrolls the note up.
- **Drafts:** one unfinished page is autosaved (`DraftStore`, complete file protection, never logged) on every change and when leaving the app. Back keeps it. If the app was closed mid-page it reopens there; otherwise home shows "Unfinished page · Continue". A locked draft needs Face ID and closes on background. Home's unfinished-page card offers **Discard** and **Continue** (user decision); discarding asks first, and a locked page needs Face ID. Saving or throwing away clears it. The saved entry is dated when submitted (entries are always for today).
- **Washi tape curves like drawing:** it follows the finger; a nearly straight drag snaps straight; doubling back takes tape up again.
- **Placed tape is fixed (user decision):** no selecting, moving or resizing, so a second stroke can start on the first. **Undo** removes the last strip. Stickers ignore touches while drawing tape.
- **The popped question sits on the page under the date (user decision)** and is saved with the entry (`Entry.question`), never mixed into the note.

## Sample data

- `Services/SampleData.swift` (**DEBUG builds only**, compiled out of release) fills December with example entries and drawn pictures once, on an empty diary. Delete the app from the simulator/device to reseed.

## Motion and feedback

- Almost none, except the floating prompt bubbles above (slow drift, soft pop). Respect Reduce Motion. No bouncing, no confetti.
- Haptics: a single light tap on save.

## Accessibility

- 44pt minimum touch targets (handwritten words need padding).
- VoiceOver labels on every doodle button; decorative sketches `.accessibilityHidden(true)`.
- Graphite on paper only for body text. Never put pencil-gray text under 15pt.

## Privacy in the UI

- Locked entries show a scribbled "locked" card in the timeline. No note text, no photo, no thumbnail until Face ID / passcode succeeds.
- A locked entry closes when the app leaves the foreground.
- State plainly in Settings who can see the diary (only whoever holds the phone) and what the backup toggle does.

## Before finishing any UI change

- [ ] Only `Ink` colors (lavender is the only cool one), nothing blue
- [ ] Hand-drawn shapes and hand fonts used everywhere
- [ ] No hero sections; layout matches the mockups in `docs/`
- [ ] Fewer words than you first wrote
- [ ] Works with large Dynamic Type
- [ ] No diary content in logs or analytics
