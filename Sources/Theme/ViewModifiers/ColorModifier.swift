//
//  ColorModifier.swift
//  Theme
//
//  Created by Praveen Prabhakar on 11/09/22.
//

import SwiftUI

public enum ColorModifierStyle {
    case foreground(color: Appearance<Color>?)
    case background(color: Appearance<Color>?, ignoreSafeArea: Bool? = false)

    /// Selects the light or dark color for the active color scheme.
    func value(_ colorScheme: ColorScheme) -> Color? {
        switch self {
        case let .foreground(color):
            return color?.value(colorScheme)
        case let .background(color, _):
            return color?.value(colorScheme)
        }
    }
}

public struct ColorModifier: ViewModifier {
    let themeValue: ColorModifierStyle
    @Environment(\.colorScheme) var colorScheme

    public init(themeValue: ColorModifierStyle) {
        self.themeValue = themeValue
    }

    /// Applies the selected color as a foreground or background treatment.
    public func body(content: Content) -> some View {
        Group {
            let color = themeValue.value(colorScheme)
            switch themeValue {
            case .foreground where color != nil:
                content.foregroundColor(color)
            case .background(_, let ignoreSafeArea) where color != nil:
                if ignoreSafeArea == true {
                    content.background(color.ignoresSafeArea(.all))
                } else {
                    content.background(color)
                }
            default:
                content
            }
        }
    }
}

public extension View {
/// Call this function to set the Color's based on ``ColorModifierStyle`` enum
/// - Parameters:
///   - name: Configured ``ColorModifierStyle`` with ``ColorSchemeValue`` color
/// - Returns: Modified ``View`` that incorporates modifier.
    func theme(_ color: ColorModifierStyle) -> some View {
        modifier(ColorModifier(themeValue: color))
    }
}

// MARK: Preview

#Preview {
    Text("""
Sample Color:
            blue foreground Color
            green background Color
""")
    .theme(.foreground(color: .init(.blue)))
    .theme(.background(color: .init(.green), ignoreSafeArea: false))
}
