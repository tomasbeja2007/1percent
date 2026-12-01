# One Percent

*A little better, every day.*

A native SwiftUI iPhone app (iOS 17+). The user chooses who they want to become, then makes one promise with a full version and a tiny version. Keeping either one moves a low sun over an open horizon. Everything is stored locally and works offline. There is no AI, no account, nothing social and no subscription.

## Open and run

1. Open **`OnePercent.xcodeproj`** in **Xcode 16 or later** (double-click it, or *File → Open…* and pick the `.xcodeproj` itself, not the folder). The project uses Xcode 16's synchronized folders, so every file under `OnePercent/` is part of the app target automatically.
2. Choose the **OnePercent** scheme and an iPhone simulator, then press Run.
3. To run on a device, pick your team under *Signing & Capabilities*. The bundle ID is `app.onepercent.OnePercent`; change it if needed.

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

The model layer in `OnePercent/Core` uses only Foundation. `CoreTests/` wraps it in a small Swift package, linked to the app's own files, so it builds and tests anywhere:

```bash
cd CoreTests
```

```bash
swift test
```

The 27 tests cover:

- local dates across DST and month and year boundaries
- recording a promise once per scheduled day
- history keeping its text and schedule through edits, pauses and archiving
- the three-active-promise limit and reordering
- every award rule, including two awards at once, Undo moving an award to the earliest remaining qualifying date, and a double record never unlocking an award early
- Today's wording
- the Progress observation
- the sunrise timing: it passes through every storyboard pose, never reverses or overshoots, and retargets from the pose currently on screen

## Layout

```
OnePercent/
  App/           App entry, root, custom tab bar
  Core/          Foundation-only model (also the OnePercentCore package)
  Design/        Tokens (charcoal → warm charcoal → apricot), type, cards, buttons
  Scene/         Horizon layers and the time-sampled sunrise driver
  Store/         AppStore (save-then-show, retry on write failure), Debug seeds
  Services/      Clock, haptics, local reminders, VoiceOver announcements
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

The app follows brief v2: deep charcoal `#1A1A1F` → warm charcoal `#2A2520` → apricot `#FFC18B`, smoked-glass cards with a restrained copper line, and the supplied `horizon-atmosphere` plate as the sky behind native ridges and sun.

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
- All 27 Core tests pass.
- The horizon composition was prototyped from the same geometry, and the four poses (before any promise, half, all kept, nothing scheduled) were checked as images.
- The award cutouts were checked on ivory and charcoal.

**Not verified:** this environment has no Xcode or iOS simulator, so the SwiftUI layer **has not been compiled or run yet**. It was written against iOS 17 APIs and reviewed by hand. The first Xcode build may surface small compile errors. Please send them over and they'll be fixed.

The brief's simulator checks are all still to do:
- Today untouched, halfway through the day, and all done
- the tiny path, full completion, Undo and relaunch
- day detail in Progress
- Settings and the editor at large text sizes
- standard and compact iPhone layouts
- VoiceOver, Reduce Motion and background/resume
- 11:48 p.m., January 1 and midyear starts, and a return after a missed week
- normal-speed recordings of the sunrise and the award reveal
