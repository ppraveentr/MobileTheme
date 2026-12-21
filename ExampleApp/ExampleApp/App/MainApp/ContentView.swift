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
            ScrollView {
                ExTextView()
                    .padding(20)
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
