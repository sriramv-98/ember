//
//  HabitDetailView.swift
//  Ember
//
//  Detail screen: stats row + a monthly calendar where completed days show 🔥.
//

import SwiftUI
import SwiftData

struct HabitDetailView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @Bindable var habit: Habit

    /// All habits, needed because re-registering reminders rebuilds the whole
    /// pending set (not just this habit's).
    @Query private var allHabits: [Habit]

    @State private var displayedMonth: Date = Calendar.current.startOfDay(for: .now)
    @State private var showDeleteConfirm = false

    private var accent: Color { Color(hex: habit.colorHex) }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                header
                statsRow
                reminderCard
                calendarCard
            }
            .padding()
        }
        .background(Color.appBackground.ignoresSafeArea())
        .navigationTitle(habit.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(role: .destructive) {
                    showDeleteConfirm = true
                } label: {
                    Image(systemName: "trash")
                }
            }
        }
        .confirmationDialog("Delete this habit?",
                            isPresented: $showDeleteConfirm,
                            titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                context.delete(habit)
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes the habit and all its history.")
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 14) {
            Text(habit.iconEmoji)
                .font(.largeTitle)
                .frame(width: 60, height: 60)
                .background(accent.opacity(0.15))
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

            VStack(alignment: .leading, spacing: 4) {
                Text(habit.name).font(.title2.weight(.semibold))
                Text(habit.cadenceDescription)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(16)
        .cardStyle()
    }

    // MARK: Stats

    private var statsRow: some View {
        HStack(spacing: 12) {
            StatTile(title: "Current", value: "\(habit.currentStreak)", caption: "day streak", accent: accent)
            StatTile(title: "Longest", value: "\(habit.longestStreak)", caption: "days", accent: accent)
            if let p = habit.periodProgress {
                StatTile(title: "This period", value: "\(p.current)/\(p.target)", caption: "done", accent: accent)
            } else {
                StatTile(title: "Total", value: "\(habit.totalCompletions)", caption: "days", accent: accent)
            }
        }
    }

    // MARK: Reminder

    private var reminderCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Toggle(isOn: $habit.remindersEnabled) {
                Label("Reminder", systemImage: "bell")
                    .font(.headline)
            }
            .tint(accent)

            if habit.remindersEnabled {
                DatePicker("Time",
                           selection: $habit.reminderTime,
                           displayedComponents: .hourAndMinute)

                Text(reminderHint)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .cardStyle()
        .onChange(of: habit.remindersEnabled) { _, enabled in
            Task {
                if enabled {
                    await NotificationManager.shared.requestAuthorization()
                }
                await NotificationManager.shared.refresh(for: allHabits)
            }
        }
        .onChange(of: habit.reminderHour) { _, _ in refreshReminders() }
        .onChange(of: habit.reminderMinute) { _, _ in refreshReminders() }
    }

    private var reminderHint: String {
        switch habit.cadence {
        case .daily:         return "A nudge each day — skipped once you've checked in."
        case .challenge:     return "A daily nudge until the challenge is complete."
        case .timesPerWeek:  return "Nudges until you hit \(habit.targetCount) this week, then quiet."
        case .timesPerMonth: return "Nudges until you hit \(habit.targetCount) this month, then quiet."
        }
    }

    private func refreshReminders() {
        Task { await NotificationManager.shared.refresh(for: allHabits) }
    }

    // MARK: Calendar

    private var calendarCard: some View {
        VStack(spacing: 14) {
            HStack {
                Button { changeMonth(-1) } label: {
                    Image(systemName: "chevron.left")
                }
                Spacer()
                Text(monthTitle)
                    .font(.headline)
                Spacer()
                Button { changeMonth(1) } label: {
                    Image(systemName: "chevron.right")
                }
                .disabled(isCurrentMonth)
            }
            .foregroundStyle(accent)

            CalendarMonthView(habit: habit, month: displayedMonth) { day in
                toggle(day)
            }
        }
        .padding(16)
        .cardStyle()
    }

    private var monthTitle: String {
        let f = DateFormatter()
        f.dateFormat = "MMMM yyyy"
        return f.string(from: displayedMonth)
    }

    private var isCurrentMonth: Bool {
        Calendar.current.isDate(displayedMonth, equalTo: .now, toGranularity: .month)
    }

    private func changeMonth(_ delta: Int) {
        if let new = Calendar.current.date(byAdding: .month, value: delta, to: displayedMonth) {
            displayedMonth = new
        }
    }

    private func toggle(_ day: Date) {
        let target = Calendar.current.startOfDay(for: day)
        guard target <= Calendar.current.startOfDay(for: .now) else { return } // no future
        if let existing = habit.entries.first(where: {
            Calendar.current.isDate($0.date, inSameDayAs: target)
        }) {
            context.delete(existing)
        } else {
            context.insert(HabitEntry(date: target, habit: habit))
        }
        refreshReminders()   // completion state affects smart-skip scheduling
    }
}

// MARK: - Stat tile

struct StatTile: View {
    let title: String
    let value: String
    let caption: String
    let accent: Color

    var body: some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title2.weight(.bold))
                .foregroundStyle(accent)
            Text(caption)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .cardStyle()
    }
}

// MARK: - Month grid

struct CalendarMonthView: View {
    let habit: Habit
    let month: Date
    let onToggle: (Date) -> Void

    private let cal = Calendar.current
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)

    private var weekdaySymbols: [String] {
        // Reorder so it matches the calendar's first weekday.
        let symbols = cal.veryShortStandaloneWeekdaySymbols
        let shift = cal.firstWeekday - 1
        return Array(symbols[shift...] + symbols[..<shift])
    }

    /// Days of the displayed month, padded with nils for the leading blanks.
    private var days: [Date?] {
        guard let interval = cal.dateInterval(of: .month, for: month),
              let range = cal.range(of: .day, in: .month, for: month) else { return [] }
        let firstDay = interval.start
        let firstWeekday = cal.component(.weekday, from: firstDay)
        let leadingBlanks = (firstWeekday - cal.firstWeekday + 7) % 7

        var result: [Date?] = Array(repeating: nil, count: leadingBlanks)
        for offset in 0..<range.count {
            result.append(cal.date(byAdding: .day, value: offset, to: firstDay))
        }
        return result
    }

    var body: some View {
        VStack(spacing: 8) {
            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(weekdaySymbols, id: \.self) { symbol in
                    Text(symbol)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }

            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(Array(days.enumerated()), id: \.offset) { _, day in
                    if let day {
                        DayCell(day: day, habit: habit) { onToggle(day) }
                    } else {
                        Color.clear.frame(height: 40)
                    }
                }
            }
        }
    }
}

struct DayCell: View {
    let day: Date
    let habit: Habit
    let onTap: () -> Void

    private let cal = Calendar.current
    private var completed: Bool { habit.isCompleted(on: day) }
    private var isToday: Bool { cal.isDateInToday(day) }
    private var isFuture: Bool { cal.startOfDay(for: day) > cal.startOfDay(for: .now) }
    private var accent: Color { Color(hex: habit.colorHex) }

    var body: some View {
        Button(action: onTap) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(completed ? accent.opacity(0.15) : Color.clear)
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(isToday ? accent : .clear, lineWidth: 1.5)
                    )

                if completed {
                    Text("🔥").font(.title3)
                } else {
                    Text("\(cal.component(.day, from: day))")
                        .font(.subheadline)
                        .foregroundStyle(isFuture ? Color.secondary.opacity(0.35) : .primary)
                }
            }
            .frame(height: 40)
        }
        .buttonStyle(.plain)
        .disabled(isFuture)
    }
}
