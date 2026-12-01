# 1%

Native SwiftUI habit and identity app for iOS 17+. "Get 1% better every day."

**Status: Phase 1, the Motion Sandbox.** The app currently launches straight into a sandbox that has every motion, glass and haptic primitive on one screen. That way the feel can be signed off on a real 120Hz iPhone before Phase 2 builds the real screens on top of it.

## Run it on your iPhone

1. Open `OnePercent.xcodeproj` in **Xcode 16 or newer**. The project uses Xcode 16's folder-synced format, so any file added under `OnePercent/` is picked up automatically.
2. Select the **OnePercent** target, open **Signing & Capabilities** and pick your **Team**. If `com.onepercent.app` is already taken on your account, change the bundle ID.
3. Choose your iPhone as the run destination and press Run. Haptics, tilt and 120Hz only work on a real device. The simulator shows none of them.

## What to test in the sandbox

The floating dock at the bottom switches between three tabs. The pill slides between them with `matchedGeometryEffect`.

**Today**
- **Breathing bubble.** It drifts on a 5.6s period. Press and drag on it: the glass dips slightly and light gathers under your finger. Tilt the phone and the highlight, rim sweep and refraction follow.
- **Check-in rows.** Tap a circle. It goes 0.88 → 1.06 → 1.0, fills pearl with a dark check, the row softens to 78%, the counter rolls and the bubble rim brightens. Haptic: a sharp tap, then a micro tick 85ms later.
- **Win the day.** Check all four. The rim reaches full pearl glow, the bubble breathes once to 1.03×, the streak rolls up and a two-beat haptic plays. The Year tab's current month gains a tick.
- **2m Mode.** The pill lights up, the bubble cross-fades to "2-Min Safety Net", and each row morphs to its 2-minute fallback, 35ms after the one above. Haptic: a soft double tap.
- **Test 3s Bubble Pop.** A 3-second Focus Timer runs. At 00:00 the bubble compresses, then snaps, a shockwave ring expands and a flash sweeps the glass, all with the pop + hum haptic. The habit auto-checks and the timer settles back to Today. Tap the "Ship one feature" row for a real 25-minute session with Pause, 2m Done and End.

**Goals (Orb Lab):** every orb size, with sliders for progress and the pearl cross-fade, plus a switch that turns ambient motion and tilt off for comparison.

**Year:** 12 monthly orbs from the start month, plus a **Haptics Lab** that fires each pattern on its own and a signature pad for the 45ms texture ticks.

Reduce Motion is respected: the ambient drift and tilt stop.

## How the orbs are made

All in-app orbs (Today bubble, Focus Timer, medallions, monthly orbs) are drawn live by one view, `ObsidianOrbView`. It is built from SwiftUI layers plus the `obsidianGlass` Metal shader (`OnePercent/Orbs/ObsidianGlass.metal`), so they animate at the display's refresh rate and react to touch and tilt.

The PNG orbs in `Shared/WidgetOrbs.xcassets` are **not** part of the app target. They are reserved for WidgetKit in Phase 4, because widgets can't run live shaders. They were also the lighting reference the shader was tuned against. `AppIcon-1024.png` is the only static image the app itself uses.

## File tree

```
OnePercent.xcodeproj/
Config/Info.plist                     120Hz (CADisableMinimumFrameDurationOnPhone), launch colour
OnePercent/
  App/OnePercentApp.swift             entry point (launches the sandbox in Phase 1)
  DesignSystem/
    OnePercentTheme.swift             locked palette, SF Pro type scale, obsidian glass
    OnePercentMotion.swift            navigation / checkIn / bubblePop springs, morph transition
    HapticsEngine.swift               every Core Haptics pattern from the spec
  Orbs/
    ObsidianOrbView.swift             the one live glass orb, 4 sizes
    ObsidianGlass.metal               specular, fresnel, caustics, finger bloom
    OrbTiltSource.swift               shared CoreMotion tilt for all visible orbs
  Components/
    FloatingTabDock.swift             3-tab dock with matchedGeometryEffect pill
    HabitCheckRow.swift               check-in row + keyframed check circle
    GlassControls.swift               2m Mode chip, streak pill, icon badge, orb buttons
  Features/FocusTimer/
    FocusTimerView.swift              Focus Timer + Bubble Pop keyframes
  Sandbox/
    MotionSandboxView.swift           Phase 1 sandbox (Today)
    SandboxLabs.swift                 Orb Lab, Year grid, Haptics Lab
  Resources/Assets.xcassets           AppIcon, AccentColor, LaunchBackground
Shared/WidgetOrbs.xcassets            PNG orbs for WidgetKit (Phase 4)
Art/Mockups/                          design mockups 01–26
Art/Reference/                        build spec PDF, original prompt, asset guide
```

## Build plan

1. **Phase 1: Motion Sandbox** (this). Waiting for on-device feedback.
2. Phase 2: SwiftData models, `MomentumEngine`, Today / Goals / Year, Sunday Review.
3. Phase 3: 17-screen onboarding + StoreKit 2 paywall.
4. Phase 4: WidgetKit, Live Activities, HealthKit auto-check.
