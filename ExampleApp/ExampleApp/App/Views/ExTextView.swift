//
//  ExTextView.swift
//  ExampleApp
//
//  Created by Praveen Prabhakar on 17/09/22.
//

import SwiftUI
import Theme

/// One sample per theme use case; light/dark is toggled from `ContentView`.
struct ExTextView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            section("Font") {
                Text("Font from theme style 'Label.Base'")
                    .style(.labelBase)
            }
            section("Semantic color (light/dark)") {
                Text("Text 'Black' in LightMode and 'White' in DarkMode")
                    .style(.labelPrimary.textNeutral)
                Text("Text 'Blue' in LightMode and 'Red' in DarkMode")
                    .style(.labelBrand.textBrand)
            }
            additionalSections
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var additionalSections: some View {
        Group {
            section("Alignment, border and background token") {
                Text("Label.Primary: centered text")
                    .padding()
                    .style(.labelPrimary.textNeutral)
            }
            section("Link colors") {
                Text("Default: read the [example](https://apple.com).")
                    .style(.labelRich)
                Text("Override: visit the [example](https://apple.com).")
                    .style(.labelRich.textNeutral.link(.textBrand))
            }
        }
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title.uppercased())
                .font(.caption)
                .foregroundColor(.secondary)
            content()
        }
    }
}

// MARK: Preview

#Preview {
    ExTextView()
        .padding()
        .task {
            await ThemeLoader.setupApplicationTheme()
        }
}
