//
//  ContentView.swift
//  ExampleApp
//
//  Created by Praveen Prabhakar on 03/09/22.
//

import SwiftUI
import Theme

struct ContentView: View {
    @AppStorage("isLightMode") private var isLightMode: Bool = true

    var body: some View {
        NavigationView {
            List {
                NavigationLink("Text") { ExamplePage(title: "Text") { ExTextView() } }
                NavigationLink("Card") { ExamplePage(title: "Card") { ExCardView() } }
                NavigationLink("Module (account)") { ExamplePage(title: "Module") { ExModuleView() } }
            }
            .navigationTitle("Mobile Theme")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Toggle(isOn: $isLightMode) {
                        Image(systemName: isLightMode ? "sun.max.fill" : "moon.fill")
                    }
                    .toggleStyle(.button)
                    .accessibilityLabel("Light mode")
                }
            }
        }
        .modifier(ColorSchemeModifier(isLightMode: $isLightMode))
    }
}

// MARK: Preview

#Preview {
    ContentView()
        .task {
            await ThemeLoader.setupApplicationTheme()
        }
}
