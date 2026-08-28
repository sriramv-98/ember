//
//  HabitListView.swift
//  Ember
//
//  Home screen: the list of habits, plus the empty state and the card.
//

import SwiftUI
import SwiftData

struct HabitListView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Habit.createdAt, order: .forward) private var habits: [Habit]
    @State private var showingAdd = false

    var body: some View {
        NavigationStack {
            ZStack {
                Color.appBackground.ignoresSafeArea()

                if habits.isEmpty {
                    EmptyStateView { showingAdd = true }
                } else {
                    ScrollView {
                        LazyVStack(spacing: 14) {
                            ForEach(habits) { habit in
                                NavigationLink {
                                    HabitDetailView(habit: habit)
                                } label: {
                                    HabitCard(habit: habit) { toggleToday(habit) }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal)
                        .padding(.top, 8)
                        .padding(.bottom, 24)
                    }
                }
            }
            .navigationTitle("Habits")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingAdd = true
                    } label: {
                        Image(systemName: "plus")
                            .font(.headline)
                    }
                    .accessibilityLabel("Add habit")
                }
            }
            .sheet(isPresented: $showingAdd, onDismiss: refreshReminders) {
                AddHabitView()
            }
            .task { await NotificationManager.shared.refresh(for: habits) }
        }
    }

    private func toggleToday(_ habit: Habit) {
        let today = Calendar.current.startOfDay(for: .now)
        if let existing = habit.entries.first(where: {
            Calendar.current.isDate($0.date, inSameDayAs: today)
        }) {
            context.delete(existing)
        } else {
            context.insert(HabitEntry(date: today, habit: habit))
        }
        refreshReminders()   // completing/uncompleting changes what's scheduled
    }

    private func refreshReminders() {
        Task { await NotificationManager.shared.refresh(for: habits) }
    }
}

// MARK: - Habit card

struct HabitCard: View {
    let habit: Habit
    let toggleToday: () -> Void

    private var doneToday: Bool { habit.isCompleted(on: .now) }
    private var accent: Color { Color(hex: habit.colorHex) }

    var body: some View {
        HStack(spacing: 14) {
            // Emoji chip
            Text(habit.iconEmoji)
                .font(.title2)
                .frame(width: 46, height: 46)
                .background(accent.opacity(0.15))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

            VStack(alignment: .leading, spacing: 4) {
                Text(habit.name)
                    .font(.headline)
                    .foregroundStyle(.primary)

                HStack(spacing: 8) {
                    Text(habit.cadenceDescription)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    if habit.currentStreak > 0 {
                        Text("🔥 \(habit.currentStreak)")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(accent)
                    }
                }

                if let progress = habit.periodProgress {
                    ProgressBar(value: progress.current, total: progress.target, color: accent)
                        .padding(.top, 4)
                }
            }

            Spacer()

            // Mark-today button
            Button(action: toggleToday) {
                Image(systemName: doneToday ? "flame.fill" : "circle")
                    .font(.title)
                    .foregroundStyle(doneToday ? accent : Color.secondary.opacity(0.4))
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(doneToday ? "Completed today" : "Mark done today")
        }
        .padding(16)
        .cardStyle()
    }
}

// MARK: - Tiny progress bar

struct ProgressBar: View {
    let value: Int
    let total: Int
    let color: Color

    private var fraction: Double {
        total > 0 ? min(1, Double(value) / Double(total)) : 0
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(color.opacity(0.15))
                    Capsule().fill(color).frame(width: geo.size.width * fraction)
                }
            }
            .frame(height: 6)

            Text("\(value)/\(total)")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }
}

// MARK: - Empty state

struct EmptyStateView: View {
    let onAdd: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            Text("🔥")
                .font(.system(size: 64))
            Text("No habits yet")
                .font(.title2.weight(.semibold))
            Text("Add your first habit and start building a streak.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)

            Button(action: onAdd) {
                Text("Add a habit")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 28)
                    .padding(.vertical, 14)
                    .background(Color(hex: "FF6B35"))
                    .clipShape(Capsule())
            }
            .padding(.top, 4)
        }
        .padding()
    }
}
