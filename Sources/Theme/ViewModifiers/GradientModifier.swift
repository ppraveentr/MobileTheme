//
//  GradientModifier.swift
//  Theme
//
//  Created by Praveen Prabhakar on 28/03/23.
//

import SwiftUI
import ThemeCore

typealias StyleGradient = ThemeModel.StyleBackground.Gradient

struct GradientModifier: ViewModifier {
	var style: StyleGradient?
	var ignoreSafeArea: Bool = false
	@Environment(\.colorScheme) var colorScheme

	/// Applies a mode-aware vertical gradient without replacing the underlying content.
	func body(content: Content) -> some View {
		if let style {
			let gradient = generateGradient(style)
			if ignoreSafeArea {
				content.background(gradient.ignoresSafeArea())
			} else {
				content.background(gradient)
			}
		} else {
			content
		}
	}
}

private extension GradientModifier {
	/// Builds a gradient with explicit stop locations when the stop count matches.
	func generateGradient(_ style: StyleGradient) -> LinearGradient {
		let colors = style.colors.map { $0.value(colorScheme) }
		if let locations = style.locations, locations.count == colors.count {
			let stops = zip(colors, locations).map { Gradient.Stop(color: $0, location: $1) }
			return LinearGradient(stops: stops, startPoint: .top, endPoint: .bottom)
		}
		return LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom)
	}
}

extension View {
	/// Applies a vertical gradient background resolved from a theme background.
	func gradientStyle(_ gradient: ThemeModel.StyleBackground.Gradient?, ignoreSafeArea: Bool = false) -> some View {
		modifier(GradientModifier(style: gradient, ignoreSafeArea: ignoreSafeArea))
	}
}
