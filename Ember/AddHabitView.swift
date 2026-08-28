//
//  AddHabitView.swift
//  Ember
//
//  Form for creating a new habit: name, emoji, cadence, accent color.
//

import SwiftUI
import SwiftData

struct AddHabitView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var emoji = "✅"
    @State private var cadence: CadenceType = .daily
    @State private var weeklyTarget = 3
    @State private var monthlyTarget = 10
    @State private var challengeDays = 30
    @State private var colorHex = AccentPalette.hexes[0]
    @State private var remindersEnabled = false
    @State private var reminderTime = Calendar.current.date(
        bySettingHour: 9, minute: 0, second: 0, of: .now) ?? .now

    private let emojiChoices = ["✅","💧","🏃","📖","🧘","💪","🥗","😴","✍️","🎯","🎸","🧹"]

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty
    }

    private var reminderHint: String {
        switch cadence {
        case .daily:         return "A nudge each day — skipped once you've checked in."
        case .challenge:     return "A daily nudge until the challenge is complete."
        case .timesPerWeek:  return "Nudges until you hit \(weeklyTarget) this week, then quiet."
        case .timesPerMonth: return "Nudges until you hit \(monthlyTarget) this month, then quiet."
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Habit") {
                    TextField("Name (e.g. Drink water)", text: $name)

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Icon").font(.caption).foregroundStyle(.secondary)
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 10) {
                            ForEach(emojiChoices, id: \.self) { choice in
                                Text(choice)
                                    .font(.title2)
                                    .frame(width: 40, height: 40)
                                    .background(emoji == choice ? Color(hex: colorHex).opacity(0.2) : Color.clear)
                                    .clipShape(RoundedRectangle(cornerRadius: 10))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10)
                                            .stroke(emoji == choice ? Color(hex: colorHex) : .clear, lineWidth: 2)
                                    )
                                    .onTapGesture { emoji = choice }
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section("Cadence") {
                    Picker("How often", selection: $cadence) {
                        ForEach(CadenceType.allCases) { type in
                            Text(type.shortLabel).tag(type)
                        }
                    }
                    .pickerStyle(.segmented)

                    switch cadence {
                    case .daily:
                        Label("Aim to do this every day.", systemImage: "calendar")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    case .timesPerWeek:
                        Stepper("\(weeklyTarget)× per week", value: $weeklyTarget, in: 1...7)
                    case .timesPerMonth:
                        Stepper("\(monthlyTarget)× per month", value: $monthlyTarget, in: 1...31)
                    case .challenge:
                        Stepper("\(challengeDays)-day challenge", value: $challengeDays, in: 1...365)
                    }
                }

                Section("Reminder") {
                    Toggle("Remind me", isOn: $remindersEnabled)
                    if remindersEnabled {
                        DatePicker("Time", selection: $reminderTime,
                                   displayedComponents: .hourAndMinute)
                        Text(reminderHint)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Section("Accent") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 8), spacing: 12) {
                        ForEach(AccentPalette.hexes, id: \.self) { hex in
                            Circle()
                                .fill(Color(hex: hex))
                                .frame(width: 30, height: 30)
                                .overlay(
                                    Circle()
                                        .stroke(Color.primary.opacity(colorHex == hex ? 0.6 : 0), lineWidth: 2)
                                        .padding(-3)
                                )
                                .onTapGesture { colorHex = hex }
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle("New Habit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(!canSave)
                }
            }
        }
    }

    private func save() {
        let comps = Calendar.current.dateComponents([.hour, .minute], from: reminderTime)
        let habit = Habit(
            name: name.trimmingCharacters(in: .whitespaces),
            iconEmoji: emoji,
            colorHex: colorHex,
            cadence: cadence,
            targetCount: cadence == .timesPerMonth ? monthlyTarget : weeklyTarget,
            challengeDays: challengeDays,
            remindersEnabled: remindersEnabled,
            reminderHour: comps.hour ?? 9,
            reminderMinute: comps.minute ?? 0
        )
        context.insert(habit)

        if remindersEnabled {
            // Ask for permission now (first time reminders are turned on),
            // then dismiss so HabitListView's onDismiss registers the window
            // after the grant resolves.
            Task {
                await NotificationManager.shared.requestAuthorization()
                dismiss()
            }
        } else {
            dismiss()
        }
    }
}
