//
//  EmberApp.swift
//  Ember — a clean, minimalist habit tracker
//

import SwiftUI
import SwiftData

@main
struct EmberApp: App {
    var body: some Scene {
        WindowGroup {
            HabitListView()
                .preferredColorScheme(.light) // light, airy aesthetic
        }
        .modelContainer(for: [Habit.self, HabitEntry.self])
    }
}
