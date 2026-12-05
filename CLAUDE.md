# Paper Trail — Scrapbook Diary

App name (user decision): "Paper Trail — Scrapbook Diary"; the home screen label is "Paper Trail". The Xcode project, targets and folders are named `PaperTrail` (user decision); only the on-device storage folder keeps the old name `DayNotes`, so don't rename it. App icon source: `tools/icon/taped-page.svg`.

Free, private diary for teenagers. No subscription, no account at launch. Product source of truth: `docs/day-notes-product-brief.md`. **Follow it strictly. If something is not covered, ASK the user. Never assume.**

## Decisions already made (from the user)

- Bundle ID is `com.bryanyyj.papertrail` (set by the user). Sticker product IDs still use the old `com.example.daynotes.stickers.` prefix.
- Device backups are **excluded by default**. Settings has an opt-in "back up my diary" toggle. The app must say plainly that a lost phone or deleted app means lost entries when it is off.
- There is **one diary**. The app lock is **per entry**: any entry can be marked locked and needs Face ID / passcode (LocalAuthentication) to open. There is no global lock.
- Entries are always created for today. Do not add backdating without asking.
- The developer works on Windows. Swift code cannot be compiled here. The Xcode project is generated on a Mac with `xcodegen generate`.

## Tech stack (do not deviate)

| Layer | Tech |
| --- | --- |
| iOS app | Swift, SwiftUI, Xcode, iOS 17+ |
| Local DB | SwiftData (`Entry` model; photo files stored separately on disk) |
| Photos / lock | PhotosUI `PhotosPicker`, AVFoundation camera (user decision), LocalAuthentication |
| Backend | Cloudflare Workers (TypeScript), Wrangler, in `backend/` |
| Sync (later, opt-in only) | D1, private R2, Sign in with Apple, `/v1` API. **Not built yet.** |

No third-party Swift packages, no analytics SDKs, no crash reporters that see diary content.

## Layout

```
PaperTrail/      SwiftUI app (see PaperTrail/CLAUDE.md for UI rules)
backend/         Worker serving public support + privacy pages (see backend/CLAUDE.md)
docs/            Product brief
project.yml      XcodeGen spec
```

## Mac setup

```
brew install xcodegen
xcodegen generate
open PaperTrail.xcodeproj
```
Then set your signing team. Run on a real device to test the camera, Face ID, and file protection.

## Hard rules

1. Build the offline diary first. Do not add sync, accounts, D1, or R2 until the user asks.
2. Each entry has a stable UUID, a timestamp (`createdAt`), and a `dayKey` string (`yyyy-MM-dd`) fixed at creation so travel or a time-zone change never moves an entry to another day.
3. Never log, print, or send note text, photos, or file names.
4. Photos are saved with complete file protection, plus a thumbnail.
5. Keep the UI rules in `PaperTrail/CLAUDE.md`. Re-read them before any UI change.
6. Commit only when the user asks.
