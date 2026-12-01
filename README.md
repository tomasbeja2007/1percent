# 1%

Native SwiftUI habit and identity app for iOS 17+. "Get 1% better every day."

Dark and calm, lit from above like Opal, with the day laid out like Tiimo. The palette is monochrome obsidian, silver and pearl. Apple's New York serif is used for big words and SF Pro for everything else, with one live glass orb per screen at most.

## Run it on your iPhone

1. Open `OnePercent.xcodeproj` in **Xcode 16 or newer**. The project uses Xcode 16's folder-synced format, so any file added under `OnePercent/` is picked up automatically.
2. Select the **OnePercent** target, open **Signing & Capabilities** and pick your **Team**. If `com.onepercent.app` is already taken on your account, change the bundle ID.
3. **To test the paywall:** go to Product → Scheme → Edit Scheme → Run → Options and set **StoreKit Configuration** to `Config/OnePercent.storekit`. The yearly ($39.99, 7-day free trial) and monthly ($7.99) plans then work in local testing without App Store Connect.
4. Choose your iPhone and press Run. Haptics, tilt and 120Hz only work on a real device.

A fresh install starts with onboarding. To see it again, delete the app from the phone and run it again.

## Run the engine tests

The momentum maths (`MomentumEngine`) is plain Swift with no UI. It lives in `OnePercent/Core` and is linked into a small Swift package that has 25 tests:

```bash
cd CoreTests && swift test
```

## What's in the app

**Onboarding (17 screens)**
- **01 Welcome:** a dark orb that gathers light with each tap: "Small steps." → "Every day." → "Massive shift."
- **02–05, 08 Conversation:** one question at a time beneath a small orb. Earlier lines fade upward and your answer echoes back in serif. The screens ask your name, age range, past attempts and what breaks your momentum, then you pick up to 4 goals (presets or your own).
- **06, 07, 15 Charts:** the 3-week cliff, the plateau of latent potential (the curve rises clearly above the expectation line after Breakthrough), and your 12-month forecast. Each one draws itself in.
- **09 Identity:** tap each identity to claim it; the orb lights as you go. You can rename any identity.
- **10 Tune:** each goal gets a daily step, a 2-minute version and an optional focus timer, with one-tap options.
- **11 Habit stacking:** attach each habit to a moment in your day (after waking up, after coffee, deep work, after lunch, after work, before bed).
- **12 Never miss twice:** exactly 7 days, Monday to Sunday, with one protected grace day and the bounce back.
- **13 Reminders:** a lock-screen preview, morning cue and streak-guard times, and the notification permission request.
- **14 Building:** your system assembling, step by step.
- **16 Pact:** a cut-glass card with your name and a finger signature. "Seal my 1% pact" unlocks once you've signed.
- **17 Paywall:** the trial timeline and two plans with live App Store prices, plus restore. Closing it still opens the app (a soft paywall). Everything you answered is saved in one step here, and Today opens on Day 1.

**Today**
- The day's name in serif, with a small orb showing today's percentage.
- The week as dates, with a bar under each that fills with that day's votes.
- A one-line Never Miss Twice rescue that offers **Do 2m**.
- Habits grouped by morning, midday and evening. Tap to check a habit off, swipe left to log the 2-minute version, and tap a timed habit for Focus.
- A **2 min** chip turns on low-energy mode for the day. Your goals sit underneath as compact tiles.

**Focus**
- A setup sheet to choose the length (−/+ or presets), then **Hold to start**.
- The running timer: the orb inside its countdown ring, +1 min, pause, 2m done, start/end/length, and what's next.
- To leave early you hold the button to confirm. At 00:00 the bubble pops and checks the habit off.

**Goals:** a summary strip and all four goals as compact rows. Goal Detail shows progress and pace, a counter for countable goals, your daily system as a sentence, the last four weeks, and a 12-month roadmap. You can add, edit or delete goals.

**Year:** days won, votes cast and Never Missed Twice %. Below that are a bar chart of the 12 months, a grid of the last 8 weeks, and milestones with progress. You'll also find the pace forecast, the Sunday Review, and the reminder settings. Earning a milestone shows a full-screen unlock moment.

**Sunday Review:** opens by itself on Sunday evenings, once a week. Three cards: your week, your most skipped habit with **Shrink to 2 min** or **Move to 8:00 AM**, and next week's pace.

**Reminders:** a morning cue and an evening streak guard for the next 7 days. They're rescheduled as you check in, so a day you've already won never gets a streak-guard nudge. During a free trial you also get a reminder 2 days before it ends.

All dates, day counts and month names come from your calendar and your start day. No year or month is written into the app.

## Before the App Store

- In App Store Connect, create the subscription group with `com.onepercent.app.yearly` (7-day free trial) and `com.onepercent.app.monthly`.
- Add a privacy policy URL. The paywall already links Apple's standard Terms of Use.
- Phase 4 (not built yet): widgets, the Focus Timer Live Activity, Apple Health auto-check, and the shared App Group store they need.

## How it fits together

- **Progress numbers.** `MomentumEngine` (in `Core/`) works on plain copies of your habits and their history. `MomentumReader` rebuilds it from SwiftData, so a check-in refreshes every number on every screen.
- **Saving.** Every check-in and Sunday Review fix goes through `HabitActions`, which keeps one log per habit per day and saves immediately.
- **Midnight.** `DayClock` rolls the app over at local midnight and whenever it comes back to the foreground.
- **Live orbs.** The orbs are drawn live by `ObsidianOrbView` with the Metal shader in `Orbs/ObsidianGlass.metal`. They breathe, follow your finger and tilt. The PNG orbs in `Shared/WidgetOrbs.xcassets` are reserved for widgets.
- **Purchases and reminders.** `PurchaseManager` handles StoreKit 2. `ReminderScheduler` and `ReminderSync` handle notifications.

## File tree

```
OnePercent.xcodeproj/
Config/                    Info.plist (120Hz, launch colour), OnePercent.storekit (local test plans)
OnePercent/
  App/                     app entry, RootView (onboarding → tabs, Focus, review), MomentumReader
  Core/                    DayKey, MomentumEngine (pure, unit-tested)
  Models/                  SwiftData models, HabitActions, TimeSlot, AnchorCue, DayClock
  Services/                PurchaseManager, ReminderScheduler, ReminderSync + reminder settings
  DesignSystem/            palette and type, motion springs, haptics
  Orbs/                    ObsidianOrbView, Metal glass shader, tilt input
  Components/              dock, buttons, chips, rows, swipe-to-2m, signature canvas
  Features/
    Onboarding/            coordinator, conversation screens, charts, system screens, paywall
    Today/                 Today, week strip, rescue line, goal tiles
    FocusTimer/            setup sheet, timer, Bubble Pop
    Goals/                 Goals, Goal Detail, goal editor
    Year/                  Year, milestone unlock moment
    Review/                Sunday Review
  Sandbox/                 Phase 1 Motion Sandbox (debug builds only, bottom of Year)
CoreTests/                 Swift package that tests OnePercent/Core
Shared/WidgetOrbs.xcassets PNG orbs for the Phase 4 widgets
Art/                       mockups, build spec, asset guide
```
