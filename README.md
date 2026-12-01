# One Percent

*A little better, every day.*

A native SwiftUI iPhone app (iOS 17+). The user chooses who they want to become, then makes one promise with a full version and a tiny version. Keeping either one moves a low sun over an open horizon. Everything is stored locally and works offline. There is no AI, no account, nothing social and no subscription.

## Open and run

1. Open **`OnePercent.xcodeproj`** in **Xcode 16 or later** (double-click it, or *File → Open…* and pick the `.xcodeproj` itself, not the folder). The project uses Xcode 16's synchronized folders, so every file under `OnePercent/` is part of the app target automatically.
2. Choose the **OnePercent** scheme and an iPhone simulator, then press Run.
3. To run on a device, pick your team under *Signing & Capabilities* for **both** targets (OnePercent and OnePercentWidgets). Bundle IDs are `com.onepercent.app` and `com.onepercent.app.widget`.

### Starting from a known state (Debug builds)

The shared scheme includes launch arguments that are off by default. Turn them on under *Edit Scheme → Run → Arguments*. Seeded states use their own file, so your real data is left alone.

| Argument | Starts with |
|---|---|
| `-OPSeed fresh` | Onboarding |
| `-OPSeed today` | One promise, nothing kept yet |
| `-OPSeed midday` | Two promises, one kept (halfway through the day) |
| `-OPSeed returning` | Some history, then more than a week away |
| `-OPSeed history` | About seven weeks with misses, tiny days, a week away and several awards |
| `-OPDate 2027-01-01T23:48:00` | The clock starts at that local time and keeps running. Use it for the 11:48 p.m., January 1 and midyear checks |

In a Debug build, **Settings → Development** shows still renders of the five sunrise storyboard poses (F0, F4, F9, F18, F30) and the four award-reveal poses for each award.

## Core logic tests (no Xcode needed)

The model layer in `Shared/Core` uses only Foundation. `CoreTests/` wraps it in a small Swift package, linked to the app's own files, so it builds and tests anywhere:

```bash
cd CoreTests
```

```bash
swift test
```

The 41 tests cover:

- local dates across DST and month and year boundaries
- recording a promise once per scheduled day
- history keeping its text and schedule through edits, pauses and archiving
- the three-active-promise limit and reordering
- every award rule, including two awards at once, Undo moving an award to the earliest remaining qualifying date, and a double record never unlocking an award early
- Today's wording
- the Progress observation
- the sunrise timing: it passes through every storyboard pose, never reverses or overshoots, and retargets from the pose currently on screen
- the three/five promise limit and reading older save files
- sync merge: devices converge, the last write wins, Undo syncs, settings stay local
- the sync key encoding and backup round-trips
- the widget snapshot
- milestones, the quiet lines, and the note surviving backup and sync

## Widgets, Live Activity, sync

- **Widgets** (extension `com.onepercent.app.widget`) come in three Home Screen sizes:
  - Small: date, first promise and its mark.
  - Medium: up to three promises with open, tiny or full, and the reminder time as a quiet "when" cue.
  - Large: a mini horizon plus the list.

  There are also Lock Screen circular (sun glyph), rectangular and inline ("One Percent · 1 of 2") widgets. Widgets only read a snapshot the app writes to the App Group after every change. The timeline turns over at each midnight by itself. There are no buttons: keeping a promise happens in the app.
- **Live Activity and Dynamic Island** start when the app opens on a day with open promises.
  - Compact view: sun and the number still open. Minimal view: sun only. Expanded view: the promises plus a horizon line that rises as they're kept.
  - It updates silently on every change and ends when the day is resolved or the date changes. No timers, no alerts.
  - Settings → *Today on the Lock Screen* turns it off.
- **Deep link**: `onepercent://today`.
- **iCloud sync** is off by default. Settings → *Sync with iCloud* uses `NSUbiquitousKeyValueStore` with the user's own iCloud account. Records are stored as promises, months of completions (with tombstones, so an Undo syncs too) and award state. On conflict the last write wins per record, by stable ID. Device settings never sync. Awards that arrive by sync don't announce.
- **Backup**: Settings → *Export backup* / *Import backup* writes or reads one JSON file. Import uses the same merge, so it never wipes anything.
- **Promise limit**: three active promises by default. Trying to add a fourth shows a calm note ("Three active promises keeps the day clear. Archive one to add another."). Settings can allow five.

### Entitlements and IDs

| What | Value |
|---|---|
| App Group (app + widget) | `group.com.onepercent.app` |
| iCloud key-value store (app) | `com.apple.developer.ubiquity-kvstore-identifier = $(TeamIdentifierPrefix)$(CFBundleIdentifier)` |
| CloudKit container, reserved for a future move to CloudKit | `iCloud.com.onepercent.app` (not used yet) |
| Live Activities | `NSSupportsLiveActivities` in `Config/Info.plist` |

The simulator needs nothing extra. **On a physical iPhone, iCloud and App Groups need a paid Apple Developer membership.** With a free account, delete the `ubiquity-kvstore-identifier` line from `Config/OnePercent.entitlements` to install. Sync then stays unavailable, and everything else works.

### Quiet moments

- **A note for later.** After choosing who they want to become, one option: "Want to leave a note for later?" It opens a field ("Anything you want to remember.") and an optional photo. Nothing confirms it. It's stored on the device (the photo beside the ledger, downscaled) and isn't shown again until a milestone.
- **Milestones.** On the 30th, 100th and 365th day with something kept, the next open fades in a full screen: the note and photo if there are any, then the date and "You've practiced on 30 days.", and a single Close. Each milestone shows once. If several are passed at once, only the highest shows.
- **Year grid** in Progress: the year as its only title, a dot per day, filled where something was kept. Tapping a dot opens that day like the calendar does.
- **"Yesterday was quiet."** appears under Today's date when yesterday had promises scheduled and none were kept. It goes once something is kept, or after leaving the app and coming back.
- **"Early days are usually quiet."** shows once, on the first Progress visit after about a week. It can be dismissed.

Not built: rest days. The year grid's lighter "rest" mark is waiting on a rest feature that doesn't exist yet. The note syncs its text only; the photo stays on the phone that took it.

## Layout

```
Shared/          Compiled into the app AND the widget extension
  Core/          Foundation-only model, sync merge, widget snapshot (tested by CoreTests)
  Design/        Tokens and type, horizon geometry, sun glyphs
  Widget/        App Group snapshot store
  LiveActivity/  ActivityKit attributes
OnePercentWidgets/  Widget extension: Home/Lock Screen widgets, Live Activity UI
OnePercent/
  App/           App entry, root, custom tab bar
  Design/        Cards, buttons, formatters
  Scene/         Horizon layers and the time-sampled sunrise driver
  Store/         AppStore (save-then-show, retry on write failure), Debug seeds
  Services/      Clock, haptics, reminders, VoiceOver, widgets/Live Activity/iCloud bridges
  Today/  Onboarding/  ProgressTab/  Promises/  Achievements/  Settings/
  Assets.xcassets
Tools/                   cutout_awards.py cleans award renders; export_catalog.py installs art
Art/                     Original renders, 1024 px masters, QA contact sheet
CoreTests/               Swift package for running Core unit tests (not the app)
```

## How it maps to the brief

- **The same saved state drives Today's light and Progress.** The ledger is one JSON file, written atomically. A change is applied to a copy, written to disk, and only then shown. If the write fails, the previous state stays on screen and a retry is offered.
- **History is honest.** A promise keeps dated *terms*, so an edit, pause or archive takes effect from today and earlier days keep the text and schedule they really had. A completion freezes the exact action text, so a past day shows "Read one page" even after the promise is renamed.
- **The sunrise.** Sun position, band opacity and check stroke are pure functions of elapsed time (`SunMath`). The storyboard poses are interpolated with monotone easing and sampled at the display's refresh rate. A new target restarts the motion from the pose currently on screen. Undo eases back within 200 ms. With Reduce Motion, the scene crossfades between still states in 100 ms. Once the motion settles, the timeline pauses and nothing redraws.
- **Tiny path.** The sheet's first line is the tiny action itself. "Mark as done" saves immediately. The sky holds its previous pose until the sheet slides away, then rises.
- **Awards** are derived from the full completion log, archived promises included. Each local date counts once for the day-count awards. Awards already earned when the app opens never announce again.
- **Reminders** are optional. Notification permission is asked only when a reminder is turned on. Each promise gets one-shot notifications for its next 14 scheduled days, a day is skipped once it's kept, and the list is rebuilt whenever anything changes or the app opens.
- **Day changes.** Today refreshes at midnight, on time-zone and significant-time changes, and on return to the foreground. If the date rolls over while a tap is in flight, nothing is recorded against the wrong day.

## Brief v2 and the supplied art

The app follows brief v2: deep charcoal `#1A1A1F` → warm charcoal `#2A2520` → apricot `#FFC18B`, cards as a lighter #1F1F27 surface with a faint edge, apricot primary buttons and dark raised secondary ones (no cream fills). The horizon fills roughly the top 40% of Today and onboarding: the supplied `horizon-atmosphere` plate is the sky, with a SwiftUI sun that's warm and visible even before anything is kept, two charcoal ridge tones, and a fade into the canvas.

**The supplied award renders had a checkerboard painted into them instead of transparency.** They were JPGs, which the brief's visual QA says to reject. `Tools/cutout_awards.py` rebuilds real transparency:

- it detects the checker by its texture, because the generated grid is irregular
- it mattes edges against the local background
- it turns the arch's opening into evenly translucent smoked glass
- it fades loose warm haze into partly transparent light

It exports 180/360/540 px catalog images and keeps 1024 px masters in `Art/Masters`. `Tools/export_catalog.py` then installs the award images, the app icon and the sky plate into the asset catalog. To swap in a new art set:

```bash
python3 Tools/cutout_awards.py <new_art_dir> /tmp/cut
```

```bash
python3 Tools/export_catalog.py /tmp/cut <new_art_dir>
```

 `Art/award-contact-sheet.png` shows all eight on ivory and on charcoal. The cutouts hold up at app sizes, but a renderer exporting true-alpha PNGs would still be better. If you get those, drop them into the asset catalog under the same names.

`One-Percent-Design-System.svg`, which the brief mentions, was not supplied. The tokens come from the brief's tables.

## Verification status

**Verified here (Linux, Swift 6.0.3):**
- The Core package builds.
- All 41 Core tests pass.
- The horizon composition was prototyped from the same geometry, and the four poses (before any promise, half, all kept, nothing scheduled) were checked as images.
- The award cutouts were checked on ivory and charcoal.

**Not verified:** this environment has no Xcode or iOS simulator, so the SwiftUI layer, the widget extension and the Live Activity **have not been compiled or run yet**. On a real iPhone, check whether the sunrise's light change reads clearly between 0 and all kept; the simulator can hide it. It was written against iOS 17 APIs and reviewed by hand. The first Xcode build may surface small compile errors. Please send them over and they'll be fixed.

The brief's simulator checks are all still to do:
- Today untouched, halfway through the day, and all done
- the tiny path, full completion, Undo and relaunch
- day detail in Progress
- Settings and the editor at large text sizes
- standard and compact iPhone layouts
- VoiceOver, Reduce Motion and background/resume
- 11:48 p.m., January 1 and midyear starts, and a return after a missed week
- normal-speed recordings of the sunrise and the award reveal
