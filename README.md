# 1%

Native SwiftUI habit and identity app for iOS 17+. "Get 1% better every day."

Dark and calm, lit from above like Opal, with the day laid out like Tiimo. The palette is monochrome obsidian, silver and pearl. Apple's New York serif is used for big words and SF Pro for everything else, with one live glass orb per screen at most.

All four phases of the build spec are built: the motion system, the core app, onboarding with the paywall, and widgets, the Live Activity and Apple Health.

## Run it on your iPhone

1. Open `OnePercent.xcodeproj` in **Xcode 16 or newer**. The project uses Xcode 16's folder-synced format, so any file added under `OnePercent/`, `Shared/` or `OnePercentWidgets/` is picked up automatically.
2. Set your **Team** on both targets under **Signing & Capabilities**: **OnePercent** and **OnePercentWidgets**. If `com.onepercent.app` is already taken on your account, change the bundle ID on both targets (the widget's must start with the app's) and the App Group to match, in `Config/*.entitlements` and `SharedStore.appGroup`.
3. Choose your iPhone and press Run. Haptics, tilt and 120Hz only work on a real device.

The shared **OnePercent** scheme already selects `Config/OnePercent.storekit`. The yearly ($39.99, 7-day free trial) and monthly ($7.99) plans therefore work in local testing without App Store Connect.

A fresh install starts with onboarding. **Settings → Start over** erases everything and starts it again.

**Demo mode (debug builds only).** Product → Scheme → Edit Scheme → Run → Arguments lists switches you can tick:
- `-demo`: 14 days of example history, kept in memory only, so your real data is untouched.
- `-onboarding 0`: jump to any onboarding screen, 0 to 16.
- `-tab year`: open on a tab.
- `-screen focus`: open a screen (`focus`, `setup`, `review`, `settings`, `goal`, `milestone`).

## Continuous checks

Every push runs two GitHub Actions workflows on a Mac:
- **iOS build** builds the app and widgets for the simulator (Debug) and for a device (Release), runs the 25 engine tests, and lists every compiler error and warning on the run.
- **iOS screenshots** runs the app in an iPhone 16 Pro simulator with demo data and captures all 25 main screens and onboarding steps.

## Run the engine tests

The momentum maths (`MomentumEngine`) is plain Swift with no UI. It lives in `Shared/Core` and is linked into a small Swift package that has 25 tests:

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

**Settings** (from Year): your name and Day 1, reminders, subscription status, manage and restore, your sealed pact, version, terms, and hold to start over.

**Widgets**
- **Today's 1%.** Small: the daily orb with today's percentage. Medium: up to 3 habits you can check off on the Home Screen without opening the app. Lock Screen: inline counter, circular gauge and a two-habit list.
- **Your Year.** Large: 12 month bars, days won, Never Missed Twice and streak, plus checkable habits.
- **Streak.** A Lock Screen flame with your streak.

All widgets refresh on every change and just after midnight.

**Live Activity:** a running Focus Timer shows on the Lock Screen and in the Dynamic Island. It follows pause and +1 min, and ends with the session.

**Apple Health:** in a goal's editor, link the habit to running, walking, cycling, swimming, strength, yoga or mindful minutes. When a matching entry is logged today, the habit checks itself off as soon as the app opens. 1% only reads from Health and never writes to it.

All dates, day counts and month names come from your calendar and your start day. No year or month is written into the app.

## Before the App Store

- In App Store Connect, create the subscription group with `com.onepercent.app.yearly` (7-day free trial) and `com.onepercent.app.monthly`.
- Add a privacy policy URL. The paywall already links Apple's standard Terms of Use.
- In the Apple Developer portal, the App ID needs the App Groups (`group.com.onepercent.app`) and HealthKit capabilities. Automatic signing adds them when your Team has a paid membership.

## How it fits together

- **Shared code.** `Shared/` is compiled into both the app and the widget extension: models, engine, theme, the store, the check-in intent and the Live Activity attributes. The store lives in the App Group, so widgets read the same data. A widget check-in makes the app reopen the store when it next comes to the front.
- **Progress numbers.** `MomentumEngine` (in `Shared/Core/`) works on plain copies of your habits and their history. `MomentumReader` rebuilds it from SwiftData, so a check-in refreshes every number on every screen.
- **Saving.** Every check-in and Sunday Review fix goes through `HabitActions`, which keeps one log per habit per day and saves immediately.
- **Midnight.** `DayClock` rolls the app over at local midnight and whenever it comes back to the foreground.
- **Live orbs.** The orbs are drawn live by `ObsidianOrbView` with the Metal shader in `Orbs/ObsidianGlass.metal`. They breathe, follow your finger and tilt. The PNG orbs in `Shared/WidgetOrbs.xcassets` are reserved for widgets.
- **Purchases and reminders.** `PurchaseManager` handles StoreKit 2. `ReminderScheduler` and `ReminderSync` handle notifications.

## File tree

```
OnePercent.xcodeproj/      app + widget targets, shared OnePercent scheme
Config/                    Info.plists, entitlements, OnePercent.storekit (local test plans)
Shared/                    compiled into the app and the widgets
  Core/                    DayKey, MomentumEngine (pure, unit-tested)
  Models/                  SwiftData models, HabitActions, TimeSlot, AnchorCue, SharedStore
  DesignSystem/            palette and type, motion springs
  Intents/                 ToggleHabitIntent (check off from a widget)
  Focus/                   Live Activity attributes
OnePercent/
  App/                     app entry, RootView, MomentumReader, DebugLaunch (debug only)
  Models/                  DayClock
  Services/                purchases, reminders, Live Activity, Apple Health
  DesignSystem/            haptics
  Orbs/                    ObsidianOrbView, Metal glass shader, tilt input
  Components/              dock, buttons, chips, rows, swipe-to-2m, signature canvas
  Features/
    Onboarding/            coordinator, conversation screens, charts, system screens, paywall
    Today/                 Today, week strip, rescue line, goal tiles
    FocusTimer/            setup sheet, timer, Bubble Pop
    Goals/                 Goals, Goal Detail, goal editor (with Apple Health link)
    Year/                  Year, milestone unlock moment
    Review/                Sunday Review
    Settings/              Settings
  Sandbox/                 Phase 1 Motion Sandbox (debug builds only, bottom of Year)
  Resources/               app icon, colours, privacy manifest
OnePercentWidgets/         widgets, Live Activity, PNG orbs, privacy manifest
CoreTests/                 Swift package that tests Shared/Core
.github/workflows/         build + tests, simulator screenshots
Art/                       mockups, build spec, asset guide
```
