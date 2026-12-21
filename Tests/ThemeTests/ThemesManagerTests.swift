//
//  ThemesManagerTests.swift
//  UnitTest
//
//  Created by Praveen Prabhakar on 03/09/22.
//

import SwiftUI
import XCTest
@testable import Theme

@MainActor
final class ThemesManagerTests: XCTestCase {
    func testSharedManagerExists() throws {
        XCTAssertNotNil(ThemesManager.shared)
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

    func testGenerateModelResolvesSemanticColorsForLightAndDarkMode() throws {
        let model = try ThemeModel.generateModel(Self.semanticThemeData())

        let titleStyle = try XCTUnwrap(model.styles[ThemeStyleID("Label.Primary").rawValue])
        let foreground = try XCTUnwrap(titleStyle.forground)
        let background = try XCTUnwrap(titleStyle.background?.color)

        XCTAssertNotNil(foreground.value(.light))
        XCTAssertNotNil(foreground.dark)
        XCTAssertNotNil(background.value(.light))
        XCTAssertNotNil(background.dark)
        XCTAssertEqual(model.themeId, "unit-test")
        XCTAssertEqual(model.schemaVersion, 1)
    }

    func testRegisterModuleNamespacesStylesForTypedLookup() async throws {
        try await ThemesManager.setupApplicationTheme(Self.semanticThemeData())
        try await ThemesManager.register(TestThemeModule(themeData: Self.semanticThemeData()))

        let style = await ThemesManager.style(ThemeStyleID("account.Label.Primary"))
        XCTAssertNotNil(style)
    }

    func testRegisterJSONModuleUsesNamespaceDeclaredInThemePayload() async throws {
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
        XCTAssertNotNil(style)
        let color = await ThemesManager.color(ColorID("account.text.primary"))
        XCTAssertNotNil(color)
    }

    func testRegisterModulePrefersProviderNamespaceOverPayloadNamespace() async throws {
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
        XCTAssertNotNil(style)
        XCTAssertNotNil(color)
        XCTAssertNil(payloadNamespacedStyle)
    }

    func testStyleGroupNameCanMatchStyleProperty() throws {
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

        XCTAssertNotNil(model.styles["Card.background"]?.font)
    }

    func testNestedStyleGroupNamesCanMatchBackgroundProperties() throws {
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

        XCTAssertNotNil(model.styles["Card.background.color"]?.font)
        XCTAssertNotNil(model.styles["Panel.background.gradient.colors"]?.font)
    }

    func testInlineBackgroundGradientStillRequiresColors() throws {
        let json = #"{"styles":{"Card":{"background":{"gradient":{}}}}}"#

        XCTAssertThrowsError(try ThemeModel.generateModel(Data(json.utf8))) { error in
            let issues = (error as? ThemeSchemaError)?.issues ?? []
            XCTAssertTrue(issues.contains("$.styles.Card.background.gradient.colors: required"))
        }
    }

    func testInlineBackgroundGradientStillValidates() throws {
        let json = ##"{"styles":{"Card":{"background":{"gradient":{"colors":["#000000","#FFFFFF"]}}}}}"##

        XCTAssertNoThrow(try ThemeSchemaValidator().validate(Data(json.utf8)))
    }

    func testMisspelledStylePropertyReportsPropertyPath() throws {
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

        XCTAssertThrowsError(try ThemeModel.generateModel(Data(json.utf8))) { error in
            let issues = (error as? ThemeSchemaError)?.issues ?? []
            XCTAssertTrue(issues.contains("$.styles.Label.Primary.foregroundColor: unknown key"))
        }
    }

    func testObjectValuedStylePropertyIsNotMisclassifiedAsAGroup() throws {
        let json = #"{"styles":{"Label":{"Primary":{"font":{"size":12}}}}}"#

        XCTAssertThrowsError(try ThemeModel.generateModel(Data(json.utf8))) { error in
            let issues = (error as? ThemeSchemaError)?.issues ?? []
            XCTAssertTrue(issues.contains("$.styles.Label.Primary.font: expected a string"))
        }
    }

    func testStyleModifierAcceptsTypedStyleIDAndColorOverride() {
        let styleID = GeneratedStyleIDs.labelPrimary
        let styledView = Text("Primary").style(styleID)
        let coloredView = Text("Primary").style(styleID[ColorID("text.primary")])
        let dotStyleView = Text("Primary").style(.labelPrimaryDot.textPrimary)

        XCTAssertEqual(styleID.rawValue, "Label.Primary")
        _ = styledView
        _ = coloredView
        _ = dotStyleView
    }

    func testLinkColorDefaultsOverridesAndCache() async throws {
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
        let base = try XCTUnwrap(baseResult)
        XCTAssertEqual(base.linkColor?.value(.light), Color(hex: "#0000FF"))
        XCTAssertEqual(base.linkColor?.value(.dark), Color(hex: "#00FFFF"))

        let overrideResult = await ThemesManager.resolvedStyle(
            styleID: id, foregroundColorID: ColorID("text"), linkColorID: ColorID("other")
        )
        let override = try XCTUnwrap(overrideResult)
        XCTAssertEqual(override.forground?.value(.light), Color(hex: "#000000"))
        XCTAssertEqual(override.linkColor?.value(.light), Color(hex: "#FF0000"))
        XCTAssertEqual(override.linkColor?.value(.dark), Color(hex: "#FF00FF"))

        let cachedBaseResult = await ThemesManager.resolvedStyle(styleID: id, foregroundColorID: nil)
        let cachedBase = try XCTUnwrap(cachedBaseResult)
        XCTAssertEqual(cachedBase.linkColor?.value(.light), Color(hex: "#0000FF"))
        let differentLinkResult = await ThemesManager.resolvedStyle(
            styleID: id, foregroundColorID: ColorID("text"), linkColorID: ColorID("link")
        )
        let differentLink = try XCTUnwrap(differentLinkResult)
        XCTAssertEqual(differentLink.linkColor?.value(.light), Color(hex: "#0000FF"))
    }

    func testLinkAndForegroundSelectionsPreserveEachOther() {
        let forward: SemanticStyle<AccountSemanticColors> = .labelPrimaryDot.textPrimary.link(.textPrimary)
        let reverse: SemanticStyle<AccountSemanticColors> = .labelPrimaryDot.link(.textPrimary).textPrimary
        XCTAssertEqual(forward.selection.semanticColor, ColorID("account.text.primary"))
        XCTAssertEqual(forward.selection.linkColor, ColorID("account.text.primary"))
        XCTAssertEqual(forward.selection, reverse.selection)
        let token = StyleToken(ThemeStyleID("Label.Rich"), foregroundColorID: ColorID("text"))
            .link(ColorID("link"))
        XCTAssertEqual(token.foregroundColorID, ColorID("text"))
        XCTAssertEqual(token.linkColorID, ColorID("link"))
        _ = Text("Read [terms](https://example.com)").style(.labelPrimaryDot.textPrimary.link(.textPrimary))
    }

    func testLinkColorRejectsInvalidAndUnknownTokens() throws {
        let wrongType = #"{"styles":{"Label":{"Rich":{"linkColor":5}}}}"#
        XCTAssertThrowsError(try ThemeModel.generateModel(Data(wrongType.utf8))) { error in
            XCTAssertTrue((error as? ThemeSchemaError)?.issues.contains(
                "$.styles.Label.Rich.linkColor: expected a string"
            ) == true)
        }
        let unknownToken = #"{"styles":{"Label":{"Rich":{"linkColor":"missing"}}}}"#
        XCTAssertThrowsError(try ThemeModel.generateModel(Data(unknownToken.utf8))) { error in
            XCTAssertEqual(error as? ThemeResolutionError, .missingToken("missing"))
        }
    }

    func testModuleLinkColorCanReferenceBaseToken() async throws {
        let base = ##"{"colors":{"link":"#0000FF"}}"##
        let module = #"{"namespace":"account","styles":{"Label":{"Rich":{"linkColor":"link"}}}}"#
        try await ThemesManager.setupApplicationTheme(Data(base.utf8))
        try await ThemesManager.register(JSONThemeModuleProvider(themeData: Data(module.utf8)))
        let result = await ThemesManager.style(ThemeStyleID("account.Label.Rich"))
        let style = try XCTUnwrap(result)
        XCTAssertEqual(style.linkColor?.value(.light), Color(hex: "#0000FF"))
    }

    func testRegisterModuleCannotOverrideExistingNamespacedStyles() async throws {
        try await ThemesManager.setupApplicationTheme(Self.semanticThemeData())
        try await ThemesManager.register(TestThemeModule(themeData: Self.semanticThemeData()))

        do {
            try await ThemesManager.register(TestThemeModule(themeData: Self.semanticThemeData()))
            XCTFail("Expected duplicate style error.")
        } catch {
            XCTAssertEqual(error as? ThemeMergeError, .duplicateStyle("account.Label.Primary"))
        }
    }

    func testStyleValueSupportsModuleNamespacedGeneratedValues() async throws {
        try await ThemesManager.setupApplicationTheme(Self.semanticThemeData())
        try await ThemesManager.register(TestThemeModule(themeData: Self.semanticThemeData()))

        XCTAssertEqual(AccountSemanticColors().textPrimary.rawValue, "account.text.primary")
        let generatedStyleID = AccountSemanticStyle.labelPrimary.selection.semanticStyle.styleID
        XCTAssertEqual(generatedStyleID.rawValue, "account.Label.Primary")
        let style = await ThemesManager.style(generatedStyleID)
        XCTAssertNotNil(style)
    }

    func testStaticMemberStyleSelectionSupportsLeadingDotSyntax() async throws {
        try await ThemesManager.setupApplicationTheme(Self.semanticThemeData())
        try await ThemesManager.register(TestThemeModule(themeData: Self.semanticThemeData()))

        let selection: SemanticStyle<AccountSemanticColors> = .labelPrimaryDot
        XCTAssertEqual(selection.selection.semanticStyle.styleID.rawValue, "account.Label.Primary")
        let style = await ThemesManager.style(selection.selection.semanticStyle.styleID)
        XCTAssertNotNil(style)
    }

    func testModuleStyleCanReferenceBaseTokens() async throws {
        try await ThemesManager.setupApplicationTheme(Self.semanticBackgroundThemeData())
        try await ThemesManager.register(BaseFallbackThemeModule(themeData: Self.moduleReferencingBaseThemeData()))

        let moduleStyle = await ThemesManager.style(ThemeStyleID("account.Label.Linked"))
        let style = try XCTUnwrap(moduleStyle)
        XCTAssertNotNil(style.forground)
        XCTAssertNotNil(style.background)
        XCTAssertNotNil(style.font)
    }

}

extension ThemesManagerTests {
    func testGenerateModelFailsForMissingSemanticAlias() throws {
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

        XCTAssertThrowsError(try ThemeModel.generateModel(Data(json.utf8))) { error in
            XCTAssertEqual(error as? ThemeResolutionError, .missingToken("palette.neutral.900"))
        }
    }

    func testGenerateModelResolvesSharedSemanticTokensWithModeOverrides() throws {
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
        XCTAssertNotNil(model.colors["surface.canvas"]?.dark)
        XCTAssertNotNil(model.colors["text.primary"]?.dark)
    }

    func testGenerateModelRejectsSemanticOverrideForUndeclaredToken() throws {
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

        XCTAssertThrowsError(try ThemeModel.generateModel(Data(json.utf8))) { error in
            XCTAssertEqual(error as? ThemeResolutionError, .unknownSemanticOverride("text.secondary"))
        }
    }

    func testGenerateModelRejectsSchemaViolations() throws {
        let json = """
        {
            "schemaVersion": "one",
            "unknownRoot": true,
            "borders": { "Card": { "shadow": { "radius": "big" } } },
            "styles": { "Label": { "Base": { "alignment": "middle" } } }
        }
        """

        XCTAssertThrowsError(try ThemeModel.generateModel(Data(json.utf8))) { error in
            let issues = (error as? ThemeSchemaError)?.issues ?? []
            XCTAssertTrue(issues.contains("$.schemaVersion: expected an integer"))
            XCTAssertTrue(issues.contains("$.unknownRoot: unknown key"))
            XCTAssertTrue(issues.contains("$.borders.Card.shadow.radius: expected a number"))
            XCTAssertTrue(issues.contains { $0.hasPrefix("$.styles.Label.Base.alignment") })
        }
    }

    func testStyleGroupCanUseStylePropertyName() throws {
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
        XCTAssertEqual(model.styles["Card.background"]?.alignment, .center)
    }

    func testGenerateModelResolvesBorderShadow() throws {
        let json = """
        {
            "schemaVersion": 1,
            "colors": { "shadow": "#000000" },
            "borders": { "Card": { "shadow": { "color": "shadow", "radius": 4, "x": 1, "y": 2 } } }
        }
        """

        let model = try ThemeModel.generateModel(Data(json.utf8))
        XCTAssertEqual(model.borders["Card"]?.shadow?.radius, 4)
        XCTAssertEqual(model.borders["Card"]?.shadow?.offsetX, 1)
        XCTAssertEqual(model.borders["Card"]?.shadow?.offsetY, 2)
    }

    func testGenerateModelFailsForCyclicAlias() throws {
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

        XCTAssertThrowsError(try ThemeModel.generateModel(Data(json.utf8))) { error in
            guard case .cyclicAlias = error as? ThemeResolutionError else {
                return XCTFail("Expected a cyclic alias error, but received: \(error)")
            }
        }
    }

    func testGenerateModelResolvesSemanticBorderTokenWithoutModeLayer() throws {
        let model = try ThemeModel.generateModel(Self.semanticBorderThemeData())
        let titleStyle = try XCTUnwrap(model.styles[ThemeStyleID("Label.Primary").rawValue])
        let border = try XCTUnwrap(titleStyle.border)
        let borderColor = try XCTUnwrap(border.color)

        XCTAssertEqual(border.thickness, 2)
        XCTAssertEqual(border.radius ?? [], [10, 0, 0, 10])
        XCTAssertNotNil(borderColor.value(.light))
        XCTAssertNotNil(borderColor.value(.dark))
    }

    func testGenerateModelResolvesSemanticBackgroundTokenWithoutModeLayer() throws {
        let model = try ThemeModel.generateModel(Self.semanticBackgroundThemeData())
        let titleStyle = try XCTUnwrap(model.styles[ThemeStyleID("Label.Primary").rawValue])
        let background = try XCTUnwrap(titleStyle.background)
        let backgroundColor = try XCTUnwrap(background.color)

        XCTAssertEqual(background.ignoringSafeArea, false)
        XCTAssertNotNil(backgroundColor.value(.light))
        XCTAssertNotNil(backgroundColor.value(.dark))
    }

    func testStyleModifierCanApplySemanticForegroundWithoutStyleForeground() async throws {
        try await ThemesManager.setupApplicationTheme(Self.semanticForegroundOverrideThemeData())

        let style = await ThemesManager.style(ThemeStyleID("Body"))
        let baseStyle = try XCTUnwrap(style)
        XCTAssertNil(baseStyle.forground)

        let resolvedStyle = await ThemesManager.resolvedStyle(
            styleID: ThemeStyleID("Body"),
            foregroundColorID: ColorID("text.brand")
        )
        let overridden = try XCTUnwrap(resolvedStyle)
        let foreground = try XCTUnwrap(overridden.forground)
        XCTAssertNotNil(foreground.value(.light))
        XCTAssertNotNil(foreground.value(.dark))
    }

    func testGenerateModelResolvesNestedStyleTemplateKeys() throws {
        let model = try ThemeModel.generateModel(Self.nestedStyleThemeData())
        XCTAssertNotNil(model.styles[ThemeStyleID("Label.Base").rawValue])
        XCTAssertNotNil(model.styles[ThemeStyleID("Label.Primary").rawValue])
    }

}

extension ThemesManagerTests {
    private static func semanticThemeData() -> Data {
        let json = """
        {
            "schemaVersion": 1,
            "themeId": "unit-test",
            "palettes": {
                "light": {
                    "neutral": { "0": "#FFFFFF", "900": "#000000" },
                    "accent": { "100": "#F9DAE0" }
                },
                "dark": {
                    "neutral": { "0": "#FFFFFF", "900": "#121212" },
                    "accent": { "100": "#EC455B" }
                }
            },
            "semantic": {
                "light": {
                    "text.primary": "{palette.neutral.900}",
                    "surface.selected": "{palette.accent.100}"
                },
                "dark": {
                    "text.primary": "{palette.neutral.0}",
                    "surface.selected": "{palette.accent.100}"
                }
            },
            "fonts": {
                "title": { "styleName": "title" }
            },
            "styles": {
                "Label.Primary": {
                    "forgroundColor": "text.primary",
                    "font": "title",
                    "background": { "color": "surface.selected" }
                }
            }
        }
        """
        return Data(json.utf8)
    }

    private static func semanticBorderThemeData() -> Data {
        let json = """
        {
            "schemaVersion": 1,
            "themeId": "unit-test-border",
            "palettes": {
                "light": {
                    "neutral": { "0": "#FFFFFF", "900": "#000000" },
                    "status": { "success": "#44CC77" }
                },
                "dark": {
                    "neutral": { "0": "#FFFFFF", "900": "#121212" },
                    "status": { "success": "#309053" }
                }
            },
            "semantic": {
                "light": {
                    "text.primary": "{palette.neutral.900}",
                    "border.success": "{palette.status.success}"
                },
                "dark": {
                    "text.primary": "{palette.neutral.0}",
                    "border.success": "{palette.status.success}"
                }
            },
            "borders": {
                "card.success": {
                    "color": "border.success",
                    "radius": [10, 0, 0, 10],
                    "thickness": 2
                }
            },
            "fonts": {
                "title": { "styleName": "title" }
            },
            "styles": {
                "Label.Primary": {
                    "forgroundColor": "text.primary",
                    "font": "title",
                    "border": "card.success"
                }
            }
        }
        """
        return Data(json.utf8)
    }

    private static func semanticForegroundOverrideThemeData() -> Data {
        let json = """
        {
            "schemaVersion": 1,
            "themeId": "unit-test-foreground-override",
            "palettes": {
                "light": {
                    "neutral": { "0": "#FFFFFF" },
                    "brand": { "600": "#2673DD" }
                },
                "dark": {
                    "neutral": { "0": "#FFFFFF" },
                    "brand": { "600": "#EE2C4A" }
                }
            },
            "semantic": {
                "light": {
                    "text.brand": "{palette.brand.600}"
                },
                "dark": {
                    "text.brand": "{palette.brand.600}"
                }
            },
            "fonts": {
                "body": { "styleName": "body" }
            },
            "styles": {
                "Body": {
                    "font": "body"
                }
            }
        }
        """
        return Data(json.utf8)
    }

    private static func semanticBackgroundThemeData() -> Data {
        let json = """
        {
            "schemaVersion": 1,
            "themeId": "unit-test-background",
            "palettes": {
                "light": {
                    "neutral": { "0": "#FFFFFF", "900": "#000000" },
                    "accent": { "100": "#F9DAE0" }
                },
                "dark": {
                    "neutral": { "0": "#FFFFFF", "900": "#121212" },
                    "accent": { "100": "#EC455B" }
                }
            },
            "semantic": {
                "light": {
                    "text.primary": "{palette.neutral.900}",
                    "surface.selected": "{palette.accent.100}"
                },
                "dark": {
                    "text.primary": "{palette.neutral.0}",
                    "surface.selected": "{palette.accent.100}"
                }
            },
            "backgrounds": {
                "card.selected": {
                    "color": "surface.selected",
                    "ignoringSafeArea": false
                }
            },
            "fonts": {
                "title": { "styleName": "title" }
            },
            "styles": {
                "Label.Primary": {
                    "forgroundColor": "text.primary",
                    "font": "title",
                    "background": "card.selected"
                }
            }
        }
        """
        return Data(json.utf8)
    }

    private static func nestedStyleThemeData() -> Data {
        let json = """
        {
            "schemaVersion": 1,
            "themeId": "unit-test-nested-styles",
            "palettes": {
                "light": {
                    "neutral": { "0": "#FFFFFF", "900": "#000000" }
                },
                "dark": {
                    "neutral": { "0": "#FFFFFF", "900": "#121212" }
                }
            },
            "semantic": {
                "light": {
                    "text.primary": "{palette.neutral.900}"
                },
                "dark": {
                    "text.primary": "{palette.neutral.0}"
                }
            },
            "fonts": {
                "title": { "styleName": "title" }
            },
            "styles": {
                "Label": {
                    "Base": {
                        "font": "title"
                    },
                    "Primary": {
                        "forgroundColor": "text.primary",
                        "font": "title"
                    }
                }
            }
        }
        """
        return Data(json.utf8)
    }

    private static func moduleReferencingBaseThemeData() -> Data {
        let json = """
        {
            "schemaVersion": 1,
            "themeId": "account-module-fallback",
            "styles": {
                "Label.Linked": {
                    "forgroundColor": "text.primary",
                    "font": "title",
                    "background": "card.selected"
                }
            }
        }
        """
        return Data(json.utf8)
    }
}

extension SemanticStyle where Colors == ThemesManagerTests.AccountSemanticColors {
    static var labelPrimaryDot: Self { .style(ThemesManagerTests.GeneratedStyleIDs.accountLabelPrimary) }
}

extension SemanticColorReference where Colors == ThemesManagerTests.AccountSemanticColors {
    static var textPrimary: Self { .init(ColorID("account.text.primary")) }
}
