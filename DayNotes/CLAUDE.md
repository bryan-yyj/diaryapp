# Frontend rules: pencil-drawn, doodly diary

The whole app should look like a page drawn in pencil on warm paper. Re-read this before touching any view.

## Look

- **Paper and graphite.** Warm cream paper, soft grain, graphite lines. Colors come only from `Ink` in `Views/Sketch.swift`:
  paper, paperDeep, graphite, pencil (gray), tomato, marigold, sage, blush.
- **Banned:** purple, violet, indigo, blue, teal-to-blue gradients, the default iOS blue tint, pure white, pure black, glassmorphism, neon, drop shadows that look like Material cards, stock gradients.
- **Light mode only** (`preferredColorScheme(.light)`). The paper look is the theme.
- **Every border is hand-drawn.** Use `SketchRect`, `SketchCircle`, `SketchBubble`, `SketchLine` and the `.sketchBox(...)` modifier. Never use `RoundedRectangle`/`Capsule` with a clean stroke. Pencil shading is a soft offset fill, not a blur shadow.
- **Seeds are stable.** Pass a fixed `seed` to sketch shapes so they do not re-wobble on every redraw. Wobble should read as a hand, not as noise.
- **Handwriting fonts only:** `Font.hand(...)` (Bradley Hand) for text, `Font.title(...)` (Noteworthy Bold) for titles. Always `relativeTo:` a text style so Dynamic Type works. SF Symbols only where a doodle would be unclear (lock, camera).

## Layout

- **No centered hero sections.** Left-aligned, slightly asymmetric, staggered. Things may sit a little off-grid, like a person drew them.
- **One job per screen.** At most one primary action visible. If a screen has more than ~5 pieces of chrome, remove some.
- **Little text.** Short, lowercase, warm copy ("nothing here yet", "need a prompt?"). No jargon, no stats, no badges, no dashboards, no onboarding carousels.
- **Calendar + timeline:** month grid on top; tap a day and its timeline opens below. Timestamps on the left on one pencil line, photo on the right, note under the photo.
- Settings and secondary actions are plain handwritten words, not icon buttons.
- Primary add button is a hand-drawn tomato circle bottom-right, not a centered tab bar.

## Prompt bubbles (from the brief)

- Three hand-drawn speech bubbles in soft colors (marigold, sage, blush), staggered, **still** (no floating animation), shown under the photo preview and above the note field.
- Tap a bubble: pin the question above the note, focus the field, keep typed words. User can switch or dismiss it.
- Text-first entries get the same bubbles via a small "need a prompt?" button.
- The pinned question is never saved into the note.
- Photo-only and text-only entries must both save. Skipping must feel obvious.

## Motion and feedback

- Almost none. Short fades only. Respect Reduce Motion. No bouncing, no confetti.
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

- [ ] Only `Ink` colors, nothing blue or purple
- [ ] Hand-drawn shapes and hand fonts used everywhere
- [ ] Nothing centered like a hero
- [ ] Fewer words than you first wrote
- [ ] Works with large Dynamic Type
- [ ] No diary content in logs or analytics
