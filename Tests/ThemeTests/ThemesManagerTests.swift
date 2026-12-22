//
//  ThemesManagerTests.swift
//  UnitTest
//
//  Created by Praveen Prabhakar on 03/09/22.
//

import SwiftUI
import Testing
@testable import Theme

extension SharedThemeTests {
    @Suite
    @MainActor
    struct ThemesManagerTests {
        @Test func testSharedManagerExists() throws {
            #expect(ThemesManager.shared === ThemesManager.shared)
        }

        struct TestThemeModule: ThemeModuleProviding {
            static let namespace = "account"
            let themeData: Data
        }

        private struct BaseFallbackThemeModule: ThemeModuleProviding {
            static let namespace = "account"
            let themeData: Data
        }

        struct AccountSemanticColors: SemanticColor {
            init() {}

            @ColorValue(module: TestThemeModule.self, "text.primary")
            var textPrimary: ColorID
        }

        private enum AccountSemanticStyle {
            @StyleValue(module: TestThemeModule.self, "Label.Primary")
            static var labelPrimary: SemanticStyle<AccountSemanticColors>
        }

        enum GeneratedStyleIDs {
            static let labelPrimary = ThemeStyleID("Label.Primary")
            static let accountLabelPrimary = ThemeStyleID("account.Label.Primary")
        }

        @Test func testGenerateModelResolvesSemanticColorsForLightAndDarkMode() throws {
            let model = try ThemeModel.generateModel(Self.semanticThemeData())

            let titleStyle = try #require(model.styles[ThemeStyleID("Label.Primary").rawValue])
            let foreground = try #require(titleStyle.forground)
            let background = try #require(titleStyle.background?.color)

            #expect(foreground.value(.light) == Color(hex: "#000000"))
            #expect(foreground.dark != nil)
            #expect(background.value(.light) == Color(hex: "#F9DAE0"))
            #expect(background.dark != nil)
            #expect(model.themeId == "unit-test")
            #expect(model.schemaVersion == 1)
        }

        @Test func testRegisterModuleNamespacesStylesForTypedLookup() async throws {
            try await ThemesManager.setupApplicationTheme(Self.semanticThemeData())
            try await ThemesManager.register(TestThemeModule(themeData: Self.semanticThemeData()))

            let style = await ThemesManager.style(ThemeStyleID("account.Label.Primary"))
            #expect(style != nil)
        }

        @Test func testRegisterJSONModuleUsesNamespaceDeclaredInThemePayload() async throws {
            let moduleData = Data(
                """
                {
                    "schemaVersion": 1,
                    "themeId": "account-module",
                    "namespace": "account",
                    "styles": {
                        "Label": {
                            "Primary": { "forgroundColor": "text.primary" }
                        }
                    },
                    "colors": {
                        "text.primary": "#000000"
                    }
                }
                """.utf8
            )

            try await ThemesManager.setupApplicationTheme(Self.semanticThemeData())
            try await ThemesManager.register(JSONThemeModuleProvider(themeData: moduleData))

            let style = await ThemesManager.style(ThemeStyleID("account.Label.Primary"))
            #expect(style != nil)
            let color = await ThemesManager.color(ColorID("account.text.primary"))
            #expect(color != nil)
        }

        @Test func testRegisterModulePrefersProviderNamespaceOverPayloadNamespace() async throws {
            let moduleData = Data(
                """
                {
                    "namespace": "vendor",
                    "styles": {
                        "Label": {
                            "Primary": { "forgroundColor": "text.primary" }
                        }
                    },
                    "colors": {
                        "text.primary": "#000000"
                    }
                }
                """.utf8
            )

            try await ThemesManager.setupApplicationTheme(Data("{}".utf8))
            try await ThemesManager.register(TestThemeModule(themeData: moduleData))

            let style = await ThemesManager.style(ThemeStyleID("account.Label.Primary"))
            let color = await ThemesManager.color(ColorID("account.text.primary"))
            let payloadNamespacedStyle = await ThemesManager.style(ThemeStyleID("vendor.Label.Primary"))
            #expect(style != nil)
            #expect(color != nil)
            #expect(payloadNamespacedStyle == nil)
        }

        @Test func testStyleGroupNameCanMatchStyleProperty() throws {
            let json = """
            {
                "fonts": { "body": { "styleName": "body" } },
                "styles": {
                    "Card": {
                        "background": { "font": "body" }
                    }
                }
            }
            """

            let model = try ThemeModel.generateModel(Data(json.utf8))

            #expect(model.styles["Card.background"]?.font != nil)
        }

        @Test func testNestedStyleGroupNamesCanMatchBackgroundProperties() throws {
            let json = """
            {
                "fonts": { "body": { "styleName": "body" } },
                "styles": {
                    "Card": {
                        "background": { "color": { "font": "body" } }
                    },
                    "Panel": {
                        "background": { "gradient": { "colors": { "font": "body" } } }
                    }
                }
            }
            """

            let model = try ThemeModel.generateModel(Data(json.utf8))

            #expect(model.styles["Card.background.color"]?.font != nil)
            #expect(model.styles["Panel.background.gradient.colors"]?.font != nil)
        }

        @Test func testInlineBackgroundGradientStillRequiresColors() throws {
            let json = #"{"styles":{"Card":{"background":{"gradient":{}}}}}"#

            let error = try #require(throws: ThemeSchemaError.self) {
                try ThemeModel.generateModel(Data(json.utf8))
            }
            #expect(error.issues.contains("$.styles.Card.background.gradient.colors: required"))
        }

        @Test func testInlineBackgroundGradientStillValidates() throws {
            let json = ##"{"styles":{"Card":{"background":{"gradient":{"colors":["#000000","#FFFFFF"]}}}}}"##

            #expect(throws: Never.self) {
                try ThemeSchemaValidator().validate(Data(json.utf8))
            }
        }

    }
}

extension SharedThemeTests.ThemesManagerTests {
    @Test func testUnknownGradientColorsAreRejected() throws {
        let named = ##"{"backgrounds":{"card":{"gradient":{"colors":["#000000","missing"]}}}}"##
        let inline = ##"{"styles":{"Card":{"background":{"gradient":{"colors":["missing","#FFFFFF"]}}}}}"##
        for json in [named, inline] {
            #expect(throws: ThemeResolutionError.missingToken("missing")) {
                try ThemeModel.generateModel(Data(json.utf8))
            }
        }
        let invalid = ##"{"backgrounds":{"card":{"gradient":{"colors":["#ZZZZZZ"]}}}}"##
        #expect(throws: ThemeResolutionError.invalidColor("#ZZZZZZ")) {
            try ThemeModel.generateModel(Data(invalid.utf8))
        }
        let invalidToken = ##"{"colors":{"primary":"#GGGGGG"},"backgrounds":{"card":{"gradient":{"colors":["primary"]}}}}"##
        #expect(throws: ThemeResolutionError.invalidColor("#GGGGGG")) {
            try ThemeModel.generateModel(Data(invalidToken.utf8))
        }
    }

    @Test func testGradientColorsCanReferenceBaseTheme() throws {
        let base = try ThemeModel.generateModel(Data(##"{"colors":{"primary":"#123456"}}"##.utf8))
        let module = ##"{"styles":{"Card":{"background":{"gradient":{"colors":["primary","#FFFFFF"]}}}}}"##
        let model = try ThemeModel.generateModel(Data(module.utf8), fallbackModel: base)
        #expect(model.styles["Card"]?.background?.gradient?.colors.count == 2)
    }

    @Test func testMisspelledStylePropertyReportsPropertyPath() throws {
        let json = """
        {
            "styles": {
                "Label": {
                    "Primary": {
                        "foregroundColor": "text.primary"
                    }
                }
            }
        }
        """

        let error = try #require(throws: ThemeSchemaError.self) {
            try ThemeModel.generateModel(Data(json.utf8))
        }
        #expect(error.issues.contains("$.styles.Label.Primary.foregroundColor: unknown key"))
    }

    @Test func testObjectValuedStylePropertyIsNotMisclassifiedAsAGroup() throws {
        let json = #"{"styles":{"Label":{"Primary":{"font":{"size":12}}}}}"#

        let error = try #require(throws: ThemeSchemaError.self) {
            try ThemeModel.generateModel(Data(json.utf8))
        }
        #expect(error.issues.contains("$.styles.Label.Primary.font: expected a string"))
    }

    @Test func testStyleModifierAcceptsTypedStyleIDAndColorOverride() {
        let styleID = GeneratedStyleIDs.labelPrimary
        let styledView = Text("Primary").style(styleID)
        let coloredView = Text("Primary").style(styleID[ColorID("text.primary")])
        let dotStyleView = Text("Primary").style(.labelPrimaryDot.textPrimary)

        #expect(styleID.rawValue == "Label.Primary")
        _ = styledView
        _ = coloredView
        _ = dotStyleView
    }

    @Test func testLinkColorDefaultsOverridesAndCache() async throws {
        let json = """
        {
            "palettes": {
                "light": { "base": { "text": "#000000", "link": "#0000FF", "other": "#FF0000" } },
                "dark": { "base": { "text": "#FFFFFF", "link": "#00FFFF", "other": "#FF00FF" } }
            },
            "semantic": {
                "text": "{palette.base.text}",
                "link": "{palette.base.link}",
                "other": "{palette.base.other}"
            },
            "styles": { "Label": { "Rich": { "forgroundColor": "text", "linkColor": "link" } } }
        }
        """
        try await ThemesManager.setupApplicationTheme(Data(json.utf8))
        let id = ThemeStyleID("Label.Rich")
        let baseResult = await ThemesManager.resolvedStyle(styleID: id, foregroundColorID: nil)
        let base = try #require(baseResult)
        #expect(base.linkColor?.value(.light) == Color(hex: "#0000FF"))
        #expect(base.linkColor?.value(.dark) == Color(hex: "#00FFFF"))

        let overrideResult = await ThemesManager.resolvedStyle(
            styleID: id, foregroundColorID: ColorID("text"), linkColorID: ColorID("other")
        )
        let override = try #require(overrideResult)
        #expect(override.forground?.value(.light) == Color(hex: "#000000"))
        #expect(override.linkColor?.value(.light) == Color(hex: "#FF0000"))
        #expect(override.linkColor?.value(.dark) == Color(hex: "#FF00FF"))

        let cachedBaseResult = await ThemesManager.resolvedStyle(styleID: id, foregroundColorID: nil)
        let cachedBase = try #require(cachedBaseResult)
        #expect(cachedBase.linkColor?.value(.light) == Color(hex: "#0000FF"))
        let differentLinkResult = await ThemesManager.resolvedStyle(
            styleID: id, foregroundColorID: ColorID("text"), linkColorID: ColorID("link")
        )
        let differentLink = try #require(differentLinkResult)
        #expect(differentLink.linkColor?.value(.light) == Color(hex: "#0000FF"))
    }

    @Test func testLinkAndForegroundSelectionsPreserveEachOther() {
        let forward: SemanticStyle<AccountSemanticColors> = .labelPrimaryDot.textPrimary.link(.textPrimary)
        let reverse: SemanticStyle<AccountSemanticColors> = .labelPrimaryDot.link(.textPrimary).textPrimary
        #expect(forward.selection.semanticColor == ColorID("account.text.primary"))
        #expect(forward.selection.linkColor == ColorID("account.text.primary"))
        #expect(forward.selection == reverse.selection)
        let token = StyleToken(ThemeStyleID("Label.Rich"), foregroundColorID: ColorID("text"))
            .link(ColorID("link"))
        #expect(token.foregroundColorID == ColorID("text"))
        #expect(token.linkColorID == ColorID("link"))
        _ = Text("Read [terms](https://example.com)").style(.labelPrimaryDot.textPrimary.link(.textPrimary))
    }

    @Test func testLinkColorRejectsInvalidAndUnknownTokens() throws {
        let wrongType = #"{"styles":{"Label":{"Rich":{"linkColor":5}}}}"#
        let error = try #require(throws: ThemeSchemaError.self) {
            try ThemeModel.generateModel(Data(wrongType.utf8))
        }
        #expect(error.issues.contains("$.styles.Label.Rich.linkColor: expected a string"))
        let unknownToken = #"{"styles":{"Label":{"Rich":{"linkColor":"missing"}}}}"#
        #expect(throws: ThemeResolutionError.missingToken("missing")) {
            try ThemeModel.generateModel(Data(unknownToken.utf8))
        }
    }

    @Test func testModuleLinkColorCanReferenceBaseToken() async throws {
        let base = ##"{"colors":{"link":"#0000FF"}}"##
        let module = #"{"namespace":"account","styles":{"Label":{"Rich":{"linkColor":"link"}}}}"#
        try await ThemesManager.setupApplicationTheme(Data(base.utf8))
        try await ThemesManager.register(JSONThemeModuleProvider(themeData: Data(module.utf8)))
        let result = await ThemesManager.style(ThemeStyleID("account.Label.Rich"))
        let style = try #require(result)
        #expect(style.linkColor?.value(.light) == Color(hex: "#0000FF"))
    }

    @Test func testRegisterModuleCannotOverrideExistingNamespacedStyles() async throws {
        try await ThemesManager.setupApplicationTheme(Self.semanticThemeData())
        try await ThemesManager.register(TestThemeModule(themeData: Self.semanticThemeData()))

        await #expect(throws: ThemeMergeError.duplicateStyle("account.Label.Primary")) {
            try await ThemesManager.register(TestThemeModule(themeData: Self.semanticThemeData()))
        }
    }

    @Test func testStyleValueSupportsModuleNamespacedGeneratedValues() async throws {
        try await ThemesManager.setupApplicationTheme(Self.semanticThemeData())
        try await ThemesManager.register(TestThemeModule(themeData: Self.semanticThemeData()))

        #expect(AccountSemanticColors().textPrimary.rawValue == "account.text.primary")
        let generatedStyleID = AccountSemanticStyle.labelPrimary.selection.semanticStyle.styleID
        #expect(generatedStyleID.rawValue == "account.Label.Primary")
        let style = await ThemesManager.style(generatedStyleID)
        #expect(style != nil)
    }

    @Test func testStaticMemberStyleSelectionSupportsLeadingDotSyntax() async throws {
        try await ThemesManager.setupApplicationTheme(Self.semanticThemeData())
        try await ThemesManager.register(TestThemeModule(themeData: Self.semanticThemeData()))

        let selection: SemanticStyle<AccountSemanticColors> = .labelPrimaryDot
        #expect(selection.selection.semanticStyle.styleID.rawValue == "account.Label.Primary")
        let style = await ThemesManager.style(selection.selection.semanticStyle.styleID)
        #expect(style != nil)
    }

    @Test func testModuleStyleCanReferenceBaseTokens() async throws {
        try await ThemesManager.setupApplicationTheme(Self.semanticBackgroundThemeData())
        try await ThemesManager.register(BaseFallbackThemeModule(themeData: Self.moduleReferencingBaseThemeData()))

        let moduleStyle = await ThemesManager.style(ThemeStyleID("account.Label.Linked"))
        let style = try #require(moduleStyle)
        #expect(style.forground != nil)
        #expect(style.background != nil)
        #expect(style.font != nil)
    }

}

extension SharedThemeTests.ThemesManagerTests {
    @Test func testGenerateModelFailsForMissingSemanticAlias() throws {
        let json = """
        {
            "schemaVersion": 1,
            "themeId": "broken",
            "palettes": {
                "light": { "neutral": { "0": "#FFFFFF" } }
            },
            "semantic": {
                "light": { "text.primary": "{palette.neutral.900}" }
            }
        }
        """

        #expect(throws: ThemeResolutionError.missingToken("palette.neutral.900")) {
            try ThemeModel.generateModel(Data(json.utf8))
        }
    }

    @Test func testGenerateModelResolvesSharedSemanticTokensWithModeOverrides() throws {
        let json = """
        {
            "schemaVersion": 1,
            "themeId": "shared-semantics",
            "palettes": {
                "light": {
                    "neutral": { "0": "#FFFFFF", "50": "#F0F2F5", "900": "#000000" }
                },
                "dark": {
                    "neutral": { "0": "#FFFFFF", "50": "#222222" }
                }
            },
            "semantic": {
                "surface.canvas": "{palette.neutral.50}",
                "text.primary": "{palette.neutral.900}"
            },
            "semanticOverrides": {
                "dark": {
                    "text.primary": "{palette.neutral.0}"
                }
            }
        }
        """

        let model = try ThemeModel.generateModel(Data(json.utf8))
        #expect(model.colors["surface.canvas"]?.dark != nil)
        #expect(model.colors["text.primary"]?.dark != nil)
    }

    @Test func testGenerateModelRejectsSemanticOverrideForUndeclaredToken() throws {
        let json = """
        {
            "schemaVersion": 1,
            "semantic": {
                "text.primary": "#000000"
            },
            "semanticOverrides": {
                "dark": {
                    "text.secondary": "#FFFFFF"
                }
            }
        }
        """

        #expect(throws: ThemeResolutionError.unknownSemanticOverride("text.secondary")) {
            try ThemeModel.generateModel(Data(json.utf8))
        }
    }

    @Test func testGenerateModelRejectsSchemaViolations() throws {
        let json = """
        {
            "schemaVersion": "one",
            "unknownRoot": true,
            "borders": { "Card": { "shadow": { "radius": "big" } } },
            "styles": { "Label": { "Base": { "alignment": "middle" } } }
        }
        """

        let error = try #require(throws: ThemeSchemaError.self) {
            try ThemeModel.generateModel(Data(json.utf8))
        }
        #expect(error.issues.contains("$.schemaVersion: expected an integer"))
        #expect(error.issues.contains("$.unknownRoot: unknown key"))
        #expect(error.issues.contains("$.borders.Card.shadow.radius: expected a number"))
        #expect(error.issues.contains { $0.hasPrefix("$.styles.Label.Base.alignment") })
    }

    @Test func testStyleGroupCanUseStylePropertyName() throws {
        let json = """
        {
            "styles": {
                "Card": {
                    "background": { "alignment": "center" }
                }
            }
        }
        """

        let model = try ThemeModel.generateModel(Data(json.utf8))
        #expect(model.styles["Card.background"]?.alignment == .center)
    }

    @Test func testGenerateModelResolvesBorderShadow() throws {
        let json = """
        {
            "schemaVersion": 1,
            "colors": { "shadow": "#000000" },
            "borders": { "Card": { "shadow": { "color": "shadow", "radius": 4, "x": 1, "y": 2 } } }
        }
        """

        let model = try ThemeModel.generateModel(Data(json.utf8))
        #expect(model.borders["Card"]?.shadow?.radius == 4)
        #expect(model.borders["Card"]?.shadow?.offsetX == 1)
        #expect(model.borders["Card"]?.shadow?.offsetY == 2)
    }

    @Test func testGenerateModelFailsForCyclicAlias() throws {
        let json = """
        {
            "schemaVersion": 1,
            "themeId": "cycle",
            "colors": {
                "a": "{b}",
                "b": "{a}"
            }
        }
        """

        let error = try #require(throws: ThemeResolutionError.self) {
            try ThemeModel.generateModel(Data(json.utf8))
        }
        guard case .cyclicAlias = error else {
            Issue.record("Expected a cyclic alias error, but received: \(error)")
            return
        }
    }

    @Test func testGenerateModelResolvesSemanticBorderTokenWithoutModeLayer() throws {
        let model = try ThemeModel.generateModel(Self.semanticBorderThemeData())
        let titleStyle = try #require(model.styles[ThemeStyleID("Label.Primary").rawValue])
        let border = try #require(titleStyle.border)
        let borderColor = try #require(border.color)

        #expect(border.thickness == 2)
        #expect(border.radius ?? [] == [10, 0, 0, 10])
        #expect(borderColor.value(.light) == Color(hex: "#44CC77"))
        #expect(borderColor.value(.dark) == Color(hex: "#309053"))
    }

    @Test func testGenerateModelResolvesSemanticBackgroundTokenWithoutModeLayer() throws {
        let model = try ThemeModel.generateModel(Self.semanticBackgroundThemeData())
        let titleStyle = try #require(model.styles[ThemeStyleID("Label.Primary").rawValue])
        let background = try #require(titleStyle.background)
        let backgroundColor = try #require(background.color)

        #expect(background.ignoringSafeArea == false)
        #expect(backgroundColor.value(.light) == Color(hex: "#F9DAE0"))
        #expect(backgroundColor.value(.dark) == Color(hex: "#EC455B"))
    }

    @Test func testStyleModifierCanApplySemanticForegroundWithoutStyleForeground() async throws {
        try await ThemesManager.setupApplicationTheme(Self.semanticForegroundOverrideThemeData())

        let style = await ThemesManager.style(ThemeStyleID("Body"))
        let baseStyle = try #require(style)
        #expect(baseStyle.forground == nil)

        let resolvedStyle = await ThemesManager.resolvedStyle(
            styleID: ThemeStyleID("Body"),
            foregroundColorID: ColorID("text.brand")
        )
        let overridden = try #require(resolvedStyle)
        let foreground = try #require(overridden.forground)
        #expect(foreground.value(.light) == Color(hex: "#2673DD"))
        #expect(foreground.value(.dark) == Color(hex: "#EE2C4A"))
    }

    @Test func testGenerateModelResolvesNestedStyleTemplateKeys() throws {
        let model = try ThemeModel.generateModel(Self.nestedStyleThemeData())
        #expect(model.styles[ThemeStyleID("Label.Base").rawValue] != nil)
        #expect(model.styles[ThemeStyleID("Label.Primary").rawValue] != nil)
    }

}

extension SemanticStyle where Colors == SharedThemeTests.ThemesManagerTests.AccountSemanticColors {
    static var labelPrimaryDot: Self { .style(SharedThemeTests.ThemesManagerTests.GeneratedStyleIDs.accountLabelPrimary) }
}

extension SemanticColorReference where Colors == SharedThemeTests.ThemesManagerTests.AccountSemanticColors {
    static var textPrimary: Self { .init(ColorID("account.text.primary")) }
}
