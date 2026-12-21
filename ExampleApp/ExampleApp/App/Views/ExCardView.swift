//
//  ExCardView.swift
//  ExampleApp
//
//  Created by Praveen Prabhakar on 17/09/22.
//

import SwiftUI
import Theme

/// Container component: background color, gradients, border and shadow.
struct ExCardView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            ExampleSection("Background color") {
                Text("Card.Solid: background color only")
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(20)
                    .style(.cardSolid)
            }
            gradientSection
            ExampleSection("Border and shadow") {
                Text("Card.Shadow: outlined border with shadow")
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(20)
                    .style(.cardShadow)
            }
        }
    }

    private var gradientSection: some View {
        ExampleSection("Gradient background") {
            VStack(spacing: 24) {
                Text("Card.Gradient: gradient from semantic tokens")
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(20)
                    .style(.cardGradient)
                Text("Card.InlineGradient: tokens, hex and locations")
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(20)
                    .style(.cardInlineGradient)
            }
        }
    }
}

// MARK: Preview

#Preview {
    ScrollView { VStack { ExCardView() }.padding() }
        .task {
            await ThemeLoader.setupApplicationTheme()
        }
}
