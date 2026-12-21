import Theme

extension SemanticStyle where Colors == CoreTheme.ColorSet {
    static var labelBase: Self { .style(CoreTheme.Styles.labelBase) }
    static var labelPrimary: Self { .style(CoreTheme.Styles.labelPrimary) }
    static var labelBrand: Self { .style(CoreTheme.Styles.labelBrand) }
    static var labelRich: Self { .style(CoreTheme.Styles.labelRich) }
    static var cardSolid: Self { .style(CoreTheme.Styles.cardSolid) }
    static var cardGradient: Self { .style(CoreTheme.Styles.cardGradient) }
    static var cardInlineGradient: Self { .style(CoreTheme.Styles.cardInlineGradient) }
    static var cardShadow: Self { .style(CoreTheme.Styles.cardShadow) }
    static var accountLabelBase: Self { .style(AccountTheme.Styles.labelBase) }
    static var accountLabelPrimary: Self { .style(AccountTheme.Styles.labelPrimary) }
    static var accountLabelBrand: Self { .style(AccountTheme.Styles.labelBrand) }
}
