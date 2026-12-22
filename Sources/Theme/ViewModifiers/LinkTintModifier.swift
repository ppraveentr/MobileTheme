import SwiftUI

struct LinkTintModifier: ViewModifier {
    let color: Appearance<Color>?
    @Environment(\.colorScheme) private var colorScheme

    @ViewBuilder
    func body(content: Content) -> some View {
        if let color {
            content.tint(color.value(colorScheme))
        } else {
            content
        }
    }
}
