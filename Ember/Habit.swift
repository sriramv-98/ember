//
//  Habit.swift
//  Ember
//
//  SwiftData models + the stats logic (streaks, cadence progress).
//

import Foundation
import SwiftData

// MARK: - Cadence

/// How often a habit is meant to be done.
enum CadenceType: String, Codable, CaseIterable, Identifiable {
    case daily          // every day
    case timesPerWeek   // X times per week
    case timesPerMonth  // X times per month
    case challenge      // do it every day for N days (e.g. a 30-day challenge)

    var id: String { rawValue }

    var shortLabel: String {
        switch self {
        case .daily:         return "Daily"
        case .timesPerWeek:  return "Per week"
        case .timesPerMonth: return "Per month"
        case .challenge:     return "Challenge"
        }
    }
}

// MARK: - Models

@Model
final class Habit {
    /// Stable identifier, used for notification request IDs.
    var id: UUID = UUID()
    var name: String
    var iconEmoji: String
    var colorHex: String
    var cadenceRaw: String
    var targetCount: Int      // used for timesPerWeek / timesPerMonth
    var challengeDays: Int    // used for .challenge
    var createdAt: Date

    // Reminders (defaults keep SwiftData migration lightweight).
    var remindersEnabled: Bool = false
    var reminderHour: Int = 9
    var reminderMinute: Int = 0

    @Relationship(deleteRule: .cascade, inverse: \HabitEntry.habit)
    var entries: [HabitEntry] = []

    init(name: String,
         iconEmoji: String = "✅",
         colorHex: String = "FF6B35",
         cadence: CadenceType = .daily,
         targetCount: Int = 3,
         challengeDays: Int = 30,
         remindersEnabled: Bool = false,
         reminderHour: Int = 9,
         reminderMinute: Int = 0,
         createdAt: Date = .now) {
        self.name = name
        self.iconEmoji = iconEmoji
        self.colorHex = colorHex
        self.cadenceRaw = cadence.rawValue
        self.targetCount = targetCount
        self.challengeDays = challengeDays
        self.remindersEnabled = remindersEnabled
        self.reminderHour = reminderHour
        self.reminderMinute = reminderMinute
        self.createdAt = createdAt
    }

    var cadence: CadenceType {
        get { CadenceType(rawValue: cadenceRaw) ?? .daily }
        set { cadenceRaw = newValue.rawValue }
    }

    /// Convenience for binding a time picker to the stored hour/minute.
    var reminderTime: Date {
        get {
            Calendar.current.date(bySettingHour: reminderHour, minute: reminderMinute,
                                  second: 0, of: .now) ?? .now
        }
        set {
            let c = Calendar.current.dateComponents([.hour, .minute], from: newValue)
            reminderHour = c.hour ?? 9
            reminderMinute = c.minute ?? 0
        }
    }
}

@Model
final class HabitEntry {
    /// Always normalized to the start of the day it represents.
    var date: Date
    var habit: Habit?

    init(date: Date, habit: Habit? = nil) {
        self.date = Calendar.current.startOfDay(for: date)
        self.habit = habit
    }
}

// MARK: - Stats & helpers

extension Habit {
    private var cal: Calendar { Calendar.current }

    /// The set of distinct days (normalized to start of day) on which this habit was completed.
    var completedDays: Set<Date> {
        Set(entries.map { cal.startOfDay(for: $0.date) })
    }

    func isCompleted(on date: Date) -> Bool {
        completedDays.contains(cal.startOfDay(for: date))
    }

    /// Consecutive days completed, ending today (or yesterday if today isn't done yet).
    var currentStreak: Int {
        let days = completedDays
        guard !days.isEmpty else { return 0 }

        var cursor = cal.startOfDay(for: .now)
        if !days.contains(cursor) {
            // Today not done yet — a streak can still be "alive" if yesterday was done.
            cursor = cal.date(byAdding: .day, value: -1, to: cursor)!
        }

        var streak = 0
        while days.contains(cursor) {
            streak += 1
            cursor = cal.date(byAdding: .day, value: -1, to: cursor)!
        }
        return streak
    }

    /// Longest run of consecutive completed days in this habit's history.
    var longestStreak: Int {
        let sorted = completedDays.sorted()
        guard let first = sorted.first else { return 0 }

        var best = 1
        var run = 1
        var previous = first
        for day in sorted.dropFirst() {
            if let next = cal.date(byAdding: .day, value: 1, to: previous),
               cal.isDate(next, inSameDayAs: day) {
                run += 1
            } else {
                run = 1
            }
            best = max(best, run)
            previous = day
        }
        return best
    }

    var totalCompletions: Int { completedDays.count }

    /// Progress within the current period, when the cadence is count-based.
    /// Returns (completed, target) for week/month/challenge, or nil for plain daily.
    var periodProgress: (current: Int, target: Int)? {
        switch cadence {
        case .daily:
            return nil
        case .timesPerWeek:
            let count = completedDays.filter {
                cal.isDate($0, equalTo: .now, toGranularity: .weekOfYear)
            }.count
            return (count, targetCount)
        case .timesPerMonth:
            let count = completedDays.filter {
                cal.isDate($0, equalTo: .now, toGranularity: .month)
            }.count
            return (count, targetCount)
        case .challenge:
            return (min(totalCompletions, challengeDays), challengeDays)
        }
    }

    var cadenceDescription: String {
        switch cadence {
        case .daily:         return "Every day"
        case .timesPerWeek:  return "\(targetCount)× per week"
        case .timesPerMonth: return "\(targetCount)× per month"
        case .challenge:     return "\(challengeDays)-day challenge"
        }
    }
}
