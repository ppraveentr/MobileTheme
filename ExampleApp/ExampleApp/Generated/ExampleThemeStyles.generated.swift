//
//  ExampleThemeStyles.generated.swift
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

extension SemanticStyle where Colors == CoreTheme.ColorSet {
    static var labelBase: Self { .style(CoreTheme.Styles.labelBase) }
    static var labelPrimary: Self { .style(CoreTheme.Styles.labelPrimary) }
    static var labelBrand: Self { .style(CoreTheme.Styles.labelBrand) }
    static var labelRich: Self { .style(CoreTheme.Styles.labelRich) }
    static var cardSolid: Self { .style(CoreTheme.Styles.cardSolid) }
    static var cardGradient: Self { .style(CoreTheme.Styles.cardGradient) }
    static var cardInlineGradient: Self { .style(CoreTheme.Styles.cardInlineGradient) }
    static var cardShadow: Self { .style(CoreTheme.Styles.cardShadow) }
}

extension SemanticColorReference where Colors == CoreTheme.ColorSet {
    static var textNeutral: Self { .init(CoreTheme.Colors.textNeutral) }
    static var textBrand: Self { .init(CoreTheme.Colors.textBrand) }
    static var textLink: Self { .init(CoreTheme.Colors.textLink) }
}
