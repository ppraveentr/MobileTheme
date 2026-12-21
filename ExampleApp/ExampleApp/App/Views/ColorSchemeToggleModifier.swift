//
//  ColorSchemeToggleModifier.swift
//  ExampleApp
//
//  Created by Praveen Prabhakar on 17/09/22.
//

import SwiftUI

/// Adds the light/dark toggle to a screen's navigation bar.
/// Apply it to every screen that should show the toggle; the choice is shared through `AppStorage`.
struct ColorSchemeToggleModifier: ViewModifier {
    @AppStorage("isLightMode") private var isLightMode: Bool = true

    func body(content: Content) -> some View {
        content.toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Toggle(isOn: $isLightMode) {
                    Image(systemName: isLightMode ? "sun.max.fill" : "moon.fill")
                }
                .toggleStyle(.button)
                .accessibilityLabel("Light mode")
            }
        }
    }
}

extension View {
    func colorSchemeToggle() -> some View {
        modifier(ColorSchemeToggleModifier())
    }
}
