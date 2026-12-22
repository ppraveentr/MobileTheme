//
//  CoreTheme+Generated.swift
//  ExampleApp
//
//  Generated from Resources/Theme.json.
//

import Foundation
import Theme

enum CoreTheme {
    enum Styles {
        static let labelBase = ThemeStyleID("Label.Base")
        static let labelPrimary = ThemeStyleID("Label.Primary")
        static let labelBrand = ThemeStyleID("Label.Brand")
        static let labelRich = ThemeStyleID("Label.Rich")
        static let cardSolid = ThemeStyleID("Card.Solid")
        static let cardGradient = ThemeStyleID("Card.Gradient")
        static let cardInlineGradient = ThemeStyleID("Card.InlineGradient")
        static let cardShadow = ThemeStyleID("Card.Shadow")
    }

    enum Colors {
        static let textNeutral = ColorID("textNeutral")
        static let textBrand = ColorID("textBrand")
        static let textLink = ColorID("textLink")
    }

    struct ColorSet: SemanticColor {
        init() {}

        @ColorValue("textNeutral")
        var textNeutral: ColorID

        @ColorValue("textBrand")
        var textBrand: ColorID

        @ColorValue("textLink")
        var textLink: ColorID
    }
}
