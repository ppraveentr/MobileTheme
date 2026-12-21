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
            section("Background color, border, alignment") {
                Text("Label.Primary: background token, border and centered text")
                    .padding()
                    .style(.labelPrimary.textNeutral)
                Text("Card.Solid: background color only")
                    .padding()
                    .style(.cardSolid)
            }
            section("Gradient background") {
                Text("Card.Gradient: gradient from semantic tokens")
                    .padding()
                    .frame(maxWidth: .infinity)
                    .style(.cardGradient)
                Text("Card.InlineGradient: tokens, hex and locations")
                    .padding()
                    .frame(maxWidth: .infinity)
                    .style(.cardInlineGradient)
            }
            section("Border shadow") {
                Text("Card.Shadow: outlined border with shadow")
                    .padding()
                    .frame(maxWidth: .infinity)
                    .style(.cardShadow)
            }
            section("Module namespace: account") {
                Text("account.Label.Base")
                    .style(.accountLabelBase)
                Text("account.Label.Primary")
                    .padding()
                    .style(.accountLabelPrimary.textNeutral)
                Text("account.Label.Brand")
                    .style(.accountLabelBrand.textBrand)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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
