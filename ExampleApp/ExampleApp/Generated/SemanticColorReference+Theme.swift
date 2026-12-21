import Theme

extension SemanticColorReference where Colors == CoreTheme.ColorSet {
    static var textNeutral: Self { .init(CoreTheme.Colors.textNeutral) }
    static var textBrand: Self { .init(CoreTheme.Colors.textBrand) }
    static var textLink: Self { .init(CoreTheme.Colors.textLink) }
}
