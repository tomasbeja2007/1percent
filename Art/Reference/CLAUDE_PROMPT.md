# Build Prompt for Claude — `1%` Native iOS App (SwiftUI, iOS 17+)

You are building **`1%`**, an evergreen native SwiftUI iOS habit & identity app inspired by *Atomic Habits*, Tiimo's calm vertical structure, and Opal / Oura optical glass craft.

## 1. Strict Visual & Evergreen Rules (Read First!)
- **FINAL LOCKED PALETTE (overrides any older color tint in early mockups):** Pure **Monochrome Obsidian (`#09090B`) + Smoked Silver & Pearl White (`#F4F4F6`, `#A1A1AA`, `#52525B`)**. Zero purple, zero mint, zero green, zero rainbow iridescence anywhere in the app. Use mockups `01`, `16`, `18`, `21`, `22`, `23`, `24`, `25`, `26` as the exact color/material truth; use the earlier onboarding/Goals mockups (`02`–`15`, `17`, `19`, `20`) strictly for **layout, hierarchy, and copy structure**, rendered in the monochrome obsidian + smoked silver palette.
- **100% EVERGREEN:** Never hardcode `"2027"`, `"New Year"`, or `"January"` anywhere in UI or copy. Everything is dynamically driven by the user's real calendar and Day count (`Day 1`, `Day 14`, current month, etc.).
- **Typography & Surface:** Native SF Pro (`rounded` or `default` clean hierarchy, tabular numerals for timers/stats), hairline frosted obsidian cards (`Color.white.opacity(0.05)` fill + `Color.white.opacity(0.11)` 1pt border), floating matte 3-tab dock (`Today`, `Goals`, `Year` with dotted ring icon).

## 2. Animation & Craft Standards (Non-Negotiable)
Animations must feel **120Hz ProMotion, Apple Design Award / Opal quality**—never generic SwiftUI default fades or linear curves:
- **Central Motion System (`OnePercentMotion.swift`):**
  - `navigation`: `.spring(response: 0.42, dampingFraction: 0.84)` — screen transitions, sheets, tab dock pill (`matchedGeometryEffect`).
  - `checkIn`: `.spring(response: 0.28, dampingFraction: 0.76)` — habit check-ins, 2m mode morph, orb rim illumination.
  - `bubblePop`: `.spring(response: 0.34, dampingFraction: 0.62)` — focus timer completion pop + shockwave ring.
  - `ambientBreath`: `TimelineView(.animation)` driving a slow 5.6s subtle specular highlight drift across the obsidian glass bubble.
- **Native Optical Glass Orbs (No Static PNGs):** Build a reusable `ObsidianOrbView` using layered SwiftUI `RadialGradient`s, `AngularGradient` specular rim arcs, inner shadow, and a lightweight Metal shader (`colorEffect` / `layerEffect`) so the Today bubble, Goal medallions, Milestone orbs, and 12 Monthly Orbs refract light smoothly at 120fps.
- **Choreographed Core Haptics (`HapticsEngine.swift`):**
  - Habit check-in: crisp `.light` impact + subtle `.rigid` peak.
  - Focus timer end (**Bubble Pop**): bubble compresses 4% for 90ms, then snaps outward with a silver-glass pop, hairline shockwave ripple, and custom Core Haptics transient pop + 180ms resonant hum, then auto-checks the habit.
  - Commitment signature (`16`): subtle continuous light texture ticks while finger draws.
  - 100% day completion: two-beat celebratory haptic cadence as the Today bubble illuminates its full pearl-silver rim and increments the current Month orb tick.

## 3. Complete Screen Flow & How Everything Connects
1. **17-Screen Onboarding + Paywall (`OnboardingCoordinator`):**
   - `01 Welcome` → `02 Name` → `03 Age Range` *(new 1-tap screen matching 02/04 style: Under 18, 18–24, 25–34, 35–44, 45+)* → `04 History Check` → `05 Momentum Blockers` → `06 3-Week Cliff` (animated curve) → `07 Plateau of Latent Potential` (animated curve rising above dotted line after Breakthrough) → `08 Goal Picker` (up to 4) → `09 Identity Orbs` (2×2 glass orbs) → `10 Tune Your Daily 1%` (functional editor for daily action + 2-min fallback) → `11 Habit Stacking Timeline` (vertical day anchors) → `12 Never Miss Twice` (exact 7 M–S floating orbs) → `13 Smart Reminders` (Lock Screen preview + 2 time pickers + `UNUserNotificationCenter`) → `14 Building Your System` (animated assembly) → `15 12-Month Trajectory` (animated dual-curve forecast) → `16 Sign Your Commitment` (chamfered obsidian glass Personal Pact card with finger signature) → `17 Paywall` (7-day trial timeline + StoreKit 2 Yearly/Monthly).
   - **Data Flow:** Every answer in screens `02`–`16` persists into SwiftData (`UserProfile`, `Goal`, `Habit`, `CommitmentSignature`) so when the user finishes `17`, **Today (`18`)** is immediately populated with their exact name, goals, identity medallions, daily 1% habits, 2-minute fallbacks, and reminder times.
2. **Main 3-Tab App (`MainTabView` with `matchedGeometryEffect` floating dock):**
   - **Tab 1 — `Today` (`18`, `22`, `23`):**
     - Top header (`Today` + date, top-right `2m Mode` Low-Energy toggle + `flame.fill` streak pill).
     - **Never Miss Twice Rescue Banner (`23`):** Automatically appears at top if any habit was missed yesterday; one tap launches or checks its 2-min version.
     - **Hero Obsidian Bubble:** Shows `Day N` + votes cast. Progressively illuminates its silver rim as habits are checked off.
     - **4 Sculpted Goal Medallions:** Tap any medallion to push straight into `Goal Detail` (`20`).
     - **`Today's 1%` Unified Card:** Tap right circle to check off (with spring + haptic + bubble rim update). Swipe left (or toggle `2m Mode`) to switch to the **2-Minute Safety Net** fallback (`23`). Tap a timed habit row to expand into the **Focus / Study Timer (`22`)** inside the bubble (with Live Activity on Lock Screen + **bubble pop & auto-check at 00:00**).
   - **Tab 2 — `Goals` (`19`, `20`):**
     - Lists active goals with sculpted monochrome medallions, identity label, and progress arc. Tapping opens `Goal Detail` (`20`) with habit editor, 2m fallback editor, timer duration, and Apple Health workout link.
   - **Tab 3 — `Year` (`21`):**
     - 4×3 grid of **12 Monthly Orbs** (current month lit in pearl-silver with miniature 31-tick progress ring; future months matte smoked obsidian).
     - Stats strip (`Days Won`, `Votes Cast`, `Never Missed Twice %`), collectible monochrome **Milestone Orbs**, and live **Pace Forecast** pill.
   - **60-Second Sunday `1% Review` Modal (`24`):**
     - Triggered automatically on Sunday evenings (or from Year/Settings): 3-card swipeable recap showing weekly win rate orb, most-skipped habit with 1-tap `Shrink to 2 min` or `Move time` fixes that immediately update SwiftData, and updated forecast.
3. **Apple Health Auto-Check (`HealthKitManager`):**
   - Optional HealthKit read permission for workouts/running/mindfulness; automatically marks linked habits complete when a matching workout is logged and triggers widget reload.
4. **WidgetKit & Live Activities (`25`, `26`):**
   - Shared App Group (`group.com.onepercent.app`) backed by SwiftData + `WidgetCenter.shared.reloadAllTimelines()` on every check-in.
   - **Home Screen (`25`):** Small `2×2` Daily Bubble, Medium `4×2` Interactive Check-in (`AppIntent` tap-to-complete without opening the app), Large `4×4` 12 Monthly Orbs year grid.
   - **Lock Screen & Dynamic Island (`26`):** Inline counter, circular progress ring, mini checklist, flame streak orb, plus frosted obsidian **Live Activity** for active Focus/Study Timer or `"1 left today"` reminder.

## 4. Build Order (Do This Step by Step!)
1. **Phase 1 — Motion Sandbox First:** Before building all 17 screens, build `OnePercentTheme`, `OnePercentMotion`, `HapticsEngine`, `ObsidianOrbView` (with Metal specular shader), and a standalone `MotionSandboxView` containing the breathing bubble, Focus Timer with **Bubble Pop** completion, interactive check-in row, 2m mode morph, and floating 3-tab dock so I can test 120Hz feel & haptics on my real iPhone first.
2. **Phase 2 — Core Engine & 3 Main Tabs:** SwiftData models (`Goal`, `Habit`, `HabitLog`, `UserProfile`), `MomentumEngine`, Today + Focus Timer + Low-Energy/Never Miss Twice, Goals + Detail, Year (12 Monthly Orbs), and Sunday Review.
3. **Phase 3 — 17-Screen Onboarding + Paywall:** Full onboarding coordinator wired into SwiftData, local notifications, and StoreKit 2.
4. **Phase 4 — WidgetKit, Live Activities & HealthKit:** App Group data sharing, all Home/Lock Screen widgets, Focus Timer Live Activity, and HealthKit auto-check.

Start by confirming your architecture and building **Phase 1 (Motion Sandbox + Core Design/Motion/Haptics files)** cleanly with zero placeholder TODOs.
