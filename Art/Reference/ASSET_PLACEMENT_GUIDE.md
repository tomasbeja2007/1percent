# Where to Use Each Asset in `1%` (For Claude / Xcode)

Add `Assets.xcassets` directly to both the **Main App target** and the **Widget Extension target** (Target Membership checked for both).

1. `AppIcon` (`AppIcon-1024.png`)
   - **Where:** Main App target `Assets.xcassets/AppIcon.appiconset`.
   - **Rule:** Solid `#09090B` RGB PNG with no alpha channel; iOS automatically applies the squircle mask.

2. `orb_obsidian_unlit` (1024×1024 transparent RGBA PNG)
   - **Where:**
     - **WidgetKit (required):** Small 2×2 Daily Bubble background, Medium 4×2 left-side daily bubble, Large 4×4 upcoming future Monthly Orbs (`Feb–Dec`), and Lock Screen Live Activity miniature orb (Apple blocks Metal shaders in WidgetKit).
     - **Main App (recommended base layer):** Base optical glass layer inside `ObsidianOrbView` for Day 1 Today Hero Bubble, Focus Timer orb, and unlit future Monthly Orbs—overlay native SwiftUI specular rim arcs, progress rings, and subtle `TimelineView` shimmer on top so it stays photorealistic at 120Hz.

3. `orb_pearl_lit` (1024×1024 transparent RGBA PNG)
   - **Where:**
     - **WidgetKit & Main App:** Current active Month orb (`Jan` on Year tab + Large 4×4 Year widget), unlocked Milestone orbs (`First Step`, `14-Day Spark`), and the **60-Second Sunday Review** hero summary orb.
     - **Cross-fade trick:** In `ObsidianOrbView`, cross-fade opacity of `orb_pearl_lit` over `orb_obsidian_unlit` (`0.0 → 1.0`) as a month or day fills toward 100%.

4. `orb_medallion_base` (1024×1024 transparent RGBA PNG)
   - **Where:**
     - **Today Tab & Goals Tab:** Base sphere behind the 4 sculpted **Goal Medallions** (overlay crisp white SF Symbol + hairline silver progress arc).
     - **Lock Screen & Year Tab:** Base sphere for the Lock Screen flame streak widget, locked Milestone orbs (with dim lock SF Symbol), and the miniature emblem on the **Sign Your Commitment** Personal Pact card (`16`).
