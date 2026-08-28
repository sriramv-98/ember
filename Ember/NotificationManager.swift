//
//  NotificationManager.swift
//  Ember
//
//  Schedules subtle, cadence-aware reminders.
//
//  iOS local notifications must be scheduled ahead of time and fire whether or
//  not the habit was done, and there's a 64-pending cap per app. So instead of
//  one repeating reminder, we register a *rolling window* of one-off reminders
//  for the next `horizonDays` and re-register whenever anything changes
//  (app launch, completion toggle, habit add/edit/delete). That lets us:
//    • skip any day the habit is already completed ("smart skip"), and
//    • for X×/week and X×/month, schedule only as many nudges as are still
//      needed to hit the target this period, then go quiet (adaptive nudge).
//

import Foundation
import UserNotifications

@MainActor
final class NotificationManager {
    static let shared = NotificationManager()

    private let center = UNUserNotificationCenter.current()
    private let horizonDays = 14   // how far ahead we pre-schedule
    private let maxPending = 60    // stay under iOS's 64-per-app cap

    private init() {}

    // MARK: Authorization

    /// Prompts for permission (called the first time a user enables reminders).
    @discardableResult
    func requestAuthorization() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    private func isAuthorized() async -> Bool {
        let status = await center.notificationSettings().authorizationStatus
        return status == .authorized || status == .provisional
    }

    // MARK: Refresh

    /// Wipes all pending reminders and re-registers the rolling window.
    /// Call on launch, after a completion toggle, and after add/edit/delete.
    func refresh(for habits: [Habit]) async {
        center.removeAllPendingNotificationRequests()
        guard await isAuthorized() else { return }

        var budget = maxPending
        for habit in habits where habit.remindersEnabled {
            for fireDate in reminderDates(for: habit) {
                guard budget > 0 else { return }
                schedule(habit: habit, at: fireDate)
                budget -= 1
            }
        }
    }

    // MARK: Scheduling

    private func schedule(habit: Habit, at date: Date) {
        let comps = Calendar.current.dateComponents(
            [.year, .month, .day, .hour, .minute], from: date
        )
        let content = UNMutableNotificationContent()
        content.title = "\(habit.iconEmoji) \(habit.name)"
        content.body = Self.message(for: habit)
        content.sound = .default

        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
        let id = "\(habit.id.uuidString)-\(Int(date.timeIntervalSince1970))"
        center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }

    private static func message(for habit: Habit) -> String {
        switch habit.cadence {
        case .daily:
            return "A gentle nudge to keep your streak going."
        case .challenge:
            return "Keep your challenge alive — one day at a time."
        case .timesPerWeek, .timesPerMonth:
            return "A little time for this today?"
        }
    }

    // MARK: Cadence-aware date computation

    /// The fire dates to schedule for a habit over the horizon.
    private func reminderDates(for habit: Habit) -> [Date] {
        let cal = Calendar.current
        let now = Date()
        let today = cal.startOfDay(for: now)
        var dates: [Date] = []

        // The habit's reminder time applied to a given day, if still in the future.
        func fireDate(on day: Date) -> Date? {
            guard let d = cal.date(bySettingHour: habit.reminderHour,
                                   minute: habit.reminderMinute,
                                   second: 0, of: day) else { return nil }
            return d > now ? d : nil
        }

        switch habit.cadence {
        case .daily:
            for offset in 0..<horizonDays {
                guard let day = cal.date(byAdding: .day, value: offset, to: today) else { continue }
                if habit.isCompleted(on: day) { continue }       // smart skip
                if let f = fireDate(on: day) { dates.append(f) }
            }

        case .challenge:
            var remaining = max(0, habit.challengeDays - habit.totalCompletions)
            guard remaining > 0 else { return [] }
            for offset in 0..<horizonDays {
                guard remaining > 0 else { break }
                guard let day = cal.date(byAdding: .day, value: offset, to: today) else { continue }
                if habit.isCompleted(on: day) { continue }
                if let f = fireDate(on: day) {
                    dates.append(f)
                    remaining -= 1
                }
            }

        case .timesPerWeek, .timesPerMonth:
            let granularity: Calendar.Component =
                habit.cadence == .timesPerWeek ? .weekOfYear : .month
            // How many nudges are still needed in each period we touch.
            var remainingByPeriod: [Date: Int] = [:]

            for offset in 0..<horizonDays {
                guard let day = cal.date(byAdding: .day, value: offset, to: today) else { continue }
                guard let interval = cal.dateInterval(of: granularity, for: day) else { continue }
                let key = interval.start

                if remainingByPeriod[key] == nil {
                    // For the current period, account for completions already logged.
                    let alreadyDone: Int
                    if cal.isDate(day, equalTo: now, toGranularity: granularity) {
                        alreadyDone = habit.completedDays.filter {
                            cal.isDate($0, equalTo: now, toGranularity: granularity)
                        }.count
                    } else {
                        alreadyDone = 0
                    }
                    remainingByPeriod[key] = max(0, habit.targetCount - alreadyDone)
                }

                if habit.isCompleted(on: day) { continue }       // smart skip
                if let remaining = remainingByPeriod[key], remaining > 0,
                   let f = fireDate(on: day) {
                    dates.append(f)
                    remainingByPeriod[key] = remaining - 1        // adaptive: stop once target met
                }
            }
        }

        return dates
    }
}
