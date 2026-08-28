//
//  Theme.swift
//  Ember
//
//  Colors and small shared style helpers.
//

import SwiftUI

extension Color {
    /// Soft off-white page background.
    static let appBackground = Color(red: 0.97, green: 0.97, blue: 0.96)
    /// White cards that sit on the background.
    static let cardBackground = Color.white

    /// Build a Color from a 6-digit hex string like "FF6B35".
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)
        let r = Double((value >> 16) & 0xFF) / 255
        let g = Double((value >> 8) & 0xFF) / 255
        let b = Double(value & 0xFF) / 255
        self = Color(red: r, green: g, blue: b)
    }
}

/// A small, friendly palette of accent colors used when creating a habit.
enum AccentPalette {
    static let hexes: [String] = [
        "FF6B35", // ember orange
        "F7B801", // amber
        "2EC4B6", // teal
        "5B8DEF", // blue
        "A06CD5", // violet
        "FF5D8F", // pink
        "5FA052", // green
        "8D8741"  // olive
    ]
}

/// Soft card styling reused across the app.
struct Card: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(Color.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .shadow(color: Color.black.opacity(0.05), radius: 10, x: 0, y: 4)
    }
}

extension View {
    func cardStyle() -> some View { modifier(Card()) }
}
