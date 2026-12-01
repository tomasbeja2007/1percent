# 1%

Native SwiftUI habit and identity app for iOS 17+. "Get 1% better every day."

**Status: Phase 2 of 4.** The real app is built: the Today, Goals and Year tabs, Goal Detail, the Focus Timer and the Sunday Review, all saved with SwiftData. Onboarding is Phase 3. Until then, the first launch sets up four example goals that you can edit or delete.

## Run it on your iPhone

1. Open `OnePercent.xcodeproj` in **Xcode 16 or newer**. The project uses Xcode 16's folder-synced format, so any file added under `OnePercent/` is picked up automatically.
2. Select the **OnePercent** target, open **Signing & Capabilities** and pick your **Team**. If `com.onepercent.app` is already taken on your account, change the bundle ID.
3. Choose your iPhone as the run destination and press Run. Haptics, tilt and 120Hz only work on a real device.

## Run the engine tests

The progress calculations (`MomentumEngine`) are plain Swift with no UI. They live in `OnePercent/Core`, and `CoreTests` links that folder into a small Swift package:

```bash
cd CoreTests && swift test
```

This works on a Mac, or on Linux with a Swift toolchain.

## What's in the app

**Today**
- Header with today's date, **Day N**, the **2m Mode** toggle and the streak.
- **Never Miss Twice banner.** If a habit got no vote yesterday and hasn't been done today, a banner offers **Do 2m**. Timed habits start a 2-minute Focus Timer; the rest log the 2-minute version straight away.
- **Live hero bubble.** It shows the day and votes cast, and its rim brightens as you check habits off. When every habit is done it reaches full glow, breathes once to 1.03× and plays a two-beat haptic.
- **Goal medallions.** Tap one to open its Goal Detail.
- **Today's 1% card.** Tap the circle to check a habit off (it logs the 2-minute version while 2m Mode is on). Swipe a row left to log its 2-minute version. Tap a timed habit to open the **Focus Timer**, which pops and checks the habit off automatically at 00:00.

**Goals and Goal Detail**
- Up to four goals, each with its identity, progress and daily step. **+** adds a goal.
- Goal Detail shows the goal's orb, the target month, progress and pace, a −/+ logger for countable goals (books, money), the habit's full setup and a 12-month roadmap.
- **Edit** or **Adjust Daily Step** changes the step, the 2-minute version, the cue, the time and the focus timer, or deletes the goal.

**Year**
- 12 monthly orbs starting from your first month. The current month is lit with one tick per day won; past months glow in proportion to their win rate.
- Days Won, Votes Cast and Never Missed Twice %.
- Milestones: First Step, 14-Day Spark, 30 Days, 100 Days.
- A live pace forecast, and a button that opens the Sunday Review any time.

**Sunday Review**
- Opens by itself on Sunday evenings, once a week.
- Three cards: your week, your most skipped habit with one-tap **Shrink to 2 min** / **Move to 8:00 AM**, and next week's pace. Ends with **Lock in next week**.

All dates and month names come from your calendar and your start day. No year or month is written into the app.

In debug builds, the Phase 1 Motion Sandbox is still at the bottom of the Year tab.

## How it fits together

- **Saving check-ins.** Every check-in, un-check and Sunday Review fix goes through `HabitActions` and is saved immediately.
- **Progress numbers.** `MomentumEngine` works on plain copies of your habits and their history. `MomentumReader` rebuilds it from SwiftData, so a check-in refreshes every number on every screen.
- **Rolling over at midnight.** `DayClock` moves the app to the new day at midnight and whenever it comes back to the foreground. Day N, the rescue banner and 2m Mode roll over without a relaunch.
- **Live orbs.** In the app, all orbs are drawn live by `ObsidianOrbView`, using SwiftUI plus the Metal shader in `OnePercent/Orbs/ObsidianGlass.metal`. The PNG orbs in `Shared/WidgetOrbs.xcassets` are not part of the app target; they are for the Phase 4 widgets.

## File tree

```
OnePercent.xcodeproj/
Config/Info.plist                     120Hz (CADisableMinimumFrameDurationOnPhone), launch colour
OnePercent/
  App/                                app entry, RootView (tabs, Focus Timer, review), MomentumReader
  Core/                               DayKey, MomentumEngine (pure, unit-tested)
  Models/                             SwiftData models, HabitActions, DayClock, starter goals
  DesignSystem/                       palette + type, OnePercentMotion springs, HapticsEngine
  Orbs/                               ObsidianOrbView, Metal glass shader, tilt input
  Components/                         dock, hero bubble, check rows, swipe-to-2m, glass controls
  Features/
    Today/                            Today + Never Miss Twice banner
    Goals/                            Goals, Goal Detail, goal editor
    Year/                             monthly orbs, stats, milestones, forecast
    Review/                           Sunday Review
    FocusTimer/                       Focus Timer + Bubble Pop
  Sandbox/                            Phase 1 Motion Sandbox (debug builds)
  Resources/Assets.xcassets           AppIcon, AccentColor, LaunchBackground
CoreTests/                            Swift package that tests OnePercent/Core
Shared/WidgetOrbs.xcassets            PNG orbs for WidgetKit (Phase 4)
Art/                                  mockups 01–26, build spec, asset guide
```

## Build plan

1. Phase 1: Motion Sandbox. Done.
2. **Phase 2: data, momentum engine, Today / Goals / Year, Sunday Review.** Done.
3. Phase 3: 17-screen onboarding, reminders (local notifications) and the StoreKit 2 paywall.
4. Phase 4: widgets (home and lock screen), Focus Timer Live Activity, Apple Health auto-check, shared App Group store.
