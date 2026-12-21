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
        ExampleSection("Background color") {
            Text("Card.Solid: background color only")
                .padding()
                .frame(maxWidth: .infinity)
                .style(.cardSolid)
        }
        ExampleSection("Gradient background") {
            Text("Card.Gradient: gradient from semantic tokens")
                .padding()
                .frame(maxWidth: .infinity)
                .style(.cardGradient)
            Text("Card.InlineGradient: tokens, hex and locations")
                .padding()
                .frame(maxWidth: .infinity)
                .style(.cardInlineGradient)
        }
        ExampleSection("Border and shadow") {
            Text("Card.Shadow: outlined border with shadow")
                .padding()
                .frame(maxWidth: .infinity)
                .style(.cardShadow)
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
