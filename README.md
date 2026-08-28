# Ember 🔥

A clean, minimalist habit tracker for iOS, built with SwiftUI + SwiftData.

## Open & run

1. Open `Ember.xcodeproj` in Xcode 15 or newer.
2. Select an iPhone simulator (or your device) and press **⌘R**.
3. Requires iOS 17.0+ (uses SwiftData).

> If Xcode shows a signing error when running on a physical device, select the
> **Ember** target → **Signing & Capabilities** → choose your personal team.
> The Simulator runs without any signing setup.

## What's in v1

- **Create habits** with a name, an emoji icon, and an accent color.
- **Flexible cadence**: every day, X× per week, X× per month, or an N-day challenge.
- **Tap to complete** — mark today done straight from the list (the circle turns into a flame).
- **Monthly calendar** on each habit's detail screen with a 🔥 on every completed day.
  Tap any past day to backfill or undo a completion.
- **Streaks**: current streak, longest streak, and period/total progress.
- All data persists locally on device via SwiftData.

## Project layout

```
Ember/
├─ EmberApp.swift        App entry point + SwiftData container
├─ Habit.swift           Models (Habit, HabitEntry) + streak/cadence logic
├─ Theme.swift           Colors, accent palette, card styling
├─ HabitListView.swift   Home list, habit card, empty state, progress bar
├─ AddHabitView.swift    New-habit form
├─ HabitDetailView.swift Stats row + monthly 🔥 calendar
└─ Assets.xcassets       App icon + accent color slots
```

## Ideas for the next iterations

A few directions worth considering as you keep improving it:

- **Reminders & notifications** — local notifications at a chosen time per habit.
- **Home Screen widget** — show today's habits and current streaks via WidgetKit.
- **Insights** — weekly/monthly completion rate, best day of week, heatmap (GitHub-style).
- **Reorder & archive** — drag to reorder habits; archive instead of delete to keep history.
- **Custom emoji/icon picker** — full emoji keyboard or SF Symbols.
- **Haptics & subtle animation** — a satisfying flame pop when you complete a habit.
- **iCloud sync** — flip SwiftData to a CloudKit-backed container so habits follow the user across devices.
- **"Skip" / rest days** — for cadences that intentionally aren't every day, so streaks aren't unfairly broken.

## A note on the data model

`Habit` stores the cadence as a string-backed `CadenceType` enum plus a `targetCount`
(for weekly/monthly) and `challengeDays` (for challenges). Completions live in a
separate `HabitEntry` model with a cascade-delete relationship, each normalized to the
start of its day so toggling and streak math stay consistent. Streak and progress
calculations are computed properties in `Habit.swift` — pure functions over the
entries, easy to unit-test later.
