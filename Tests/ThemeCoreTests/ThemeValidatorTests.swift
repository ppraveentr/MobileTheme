//
//  ThemeValidatorTests.swift
//  ThemeCoreTests
//

import Foundation
import Testing
@testable import ThemeCore

@Suite
struct ThemeValidatorTests {
    private func payload(_ json: String) throws -> ThemeJSONModel {
        try JSONDecoder().decode(ThemeJSONModel.self, from: Data(json.utf8))
    }

    @Test func testValidThemeHasNoIssues() throws {
        let theme = try payload("""
        {"semantic":{"light":{"text":"#000000"},"dark":{"text":"#FFFFFF"}},
         "fonts":{"title":{"styleName":"title"}},
         "styles":{"Label":{"Base":{"font":"title","forgroundColor":"text"}}}}
        """)
        #expect(ThemeValidator().validate(theme).isEmpty)
    }

    @Test func testColorValuesAndAliasesAreValidated() throws {
        let valid = try payload(##"""
        {"colors":{"short":"#abc","long":"#112233","alpha":"#FF112233",
                   "appearance":"#123,,#ABCDEF","alias":"{short}"}}
        """##)
        #expect(ThemeValidator().validate(valid).isEmpty)

        let invalid = try payload(##"""
        {"colors":{"plain":"not-a-color","badHex":"#12345G","empty":"","alias":"{plain}",
                   "badAppearance":"#123,,oops"}}
        """##)
        let issues = ThemeValidator().validate(invalid)
        for key in ["plain", "badHex", "empty", "alias", "badAppearance"] {
            #expect(issues.contains { $0.kind == .invalidColor && $0.location == "light.\(key)" })
        }
    }

    @Test func testPaletteAndSemanticColorsAreValidatedByMode() throws {
        let theme = try payload(##"""
        {"palettes":{"light":{"base":{"main":"invalid"}},"dark":{"base":{"main":"#000"}}},
         "semantic":{"light":{"text":"{palette.base.main}"},"dark":{"text":"#badhex"}}}
        """##)
        let issues = ThemeValidator().validate(theme)
        #expect(issues.contains { $0.kind == .invalidColor && $0.location == "light.palette.base.main" })
        #expect(issues.contains { $0.kind == .invalidColor && $0.location == "light.text" })
        #expect(issues.contains { $0.kind == .invalidColor && $0.location == "dark.text" })
    }

    @Test func testGradientLiteralColorsAreValidated() throws {
        let theme = try payload(##"""
        {"backgrounds":{"card":{"gradient":{"colors":["#ZZZZZZ"]}}},
         "styles":{"Card":{"background":{"gradient":{"colors":["#12345"]}}}}}
        """##)
        let issues = ThemeValidator().validate(theme)
        #expect(issues.contains { $0.kind == .invalidColor && $0.location == "backgrounds.card.gradient" })
        #expect(issues.contains { $0.kind == .invalidColor && $0.location == "styles.Card.background.gradient" })
    }

    @Test func testInlineBackgroundAndPropertyNamedStyleGroups() throws {
        let theme = try payload(##"""
        {"styles":{
          "Card":{"background":{"gradient":{"colors":["#000","#FFF"]}}},
          "Panel":{"background":{"gradient":{"colors":{"font":"body"}}}}
        }}
        """##)
        let styles = theme.flattenedStyles()
        #expect(styles["Card"]?.background?.value?.gradient?.colors == ["#000", "#FFF"])
        #expect(styles["Panel.background.gradient.colors"]?.font == "body")
    }

    @Test func testSchemaDistinguishesBooleansFromNumbers() throws {
        let valid = Data(#"{"schemaVersion":1,"backgrounds":{"card":{"ignoringSafeArea":true}}}"#.utf8)
        #expect(throws: Never.self) {
            try ThemeSchemaValidator().validate(valid)
        }
        let invalid = Data(#"{"schemaVersion":true,"backgrounds":{"card":{"ignoringSafeArea":1}}}"#.utf8)
        let error = try #require(throws: ThemeSchemaError.self) {
            try ThemeSchemaValidator().validate(invalid)
        }
        #expect(error.issues.contains("$.schemaVersion: expected an integer"))
        #expect(error.issues.contains("$.backgrounds.card.ignoringSafeArea: expected a boolean"))
    }

    @Test func testReportsAllProblemsAtOnce() throws {
        let theme = try payload("""
        {"semantic":{"light":{"a":"{b}","b":"{a}","onlyLight":"#000000"},"dark":{"a":"#111111","b":"#222222"}},
         "styles":{"Label":{"Base":{"font":"missing","border":"nope"}}}}
        """)
        let kinds = Set(ThemeValidator().validate(theme).map(\.kind))
        #expect(kinds == [.cyclicAlias, .modeMismatch, .missingToken])
    }

    @Test func testExternalTokensSatisfyModuleReferences() throws {
        let theme = try payload(#"{"styles":{"Card":{"font":"baseTitle"}}}"#)
        #expect(!ThemeValidator().validate(theme).isEmpty)

        var external = ThemeValidator.ExternalTokens()
        external.fonts = ["baseTitle"]
        #expect(ThemeValidator().validate(theme, external: external).isEmpty)
    }

    @Test func testSharedSemanticsOverridesAndThemeReferences() throws {
        let json = """
        {
          "palettes": {
            "light": { "brand": { "link": "#0000FF" } },
            "dark": { "brand": { "link": "#00FFFF", "shadow": "#333333" } }
          },
          "semantic": { "link": "{palette.brand.link}", "shadow": "{palette.brand.link}" },
          "semanticOverrides": { "dark": { "shadow": "{palette.brand.shadow}" } },
          "backgrounds": { "card": { "gradient": { "colors": ["link", "#FFFFFF"] } } },
          "borders": { "card": { "shadow": { "color": "shadow", "x": 1, "y": 2 } } },
          "styles": { "Label": { "Rich": { "linkColor": "link", "background": "card", "border": "card" } } }
        }
        """
        #expect(try ThemeValidation.validate(Data(json.utf8)).isEmpty)
    }

    @Test func testValidationRejectsUnknownOverrideAndLinkColor() throws {
        let json = """
        {
          "semantic": { "text": "#000000" },
          "semanticOverrides": { "dark": { "unknown": "#FFFFFF" } },
          "styles": { "Label": { "Rich": { "linkColor": "missing" } } }
        }
        """
        let issues = try ThemeValidation.validate(Data(json.utf8))
        #expect(issues.contains { $0.contains("semanticOverrides.dark.unknown") })
        #expect(issues.contains { $0.contains("styles.Label.Rich.linkColor") })
    }

    @Test func testValidationChecksSchemaForPayloadAndBase() throws {
        let malformed = Data(#"{"unexpected":true}"#.utf8)
        let valid = Data(##"{"colors":{"primary":"#000000"}}"##.utf8)
        #expect(throws: (any Error).self) {
            try ThemeValidation.validate(malformed)
        }
        #expect(throws: (any Error).self) {
            try ThemeValidation.validate(valid, base: malformed)
        }
    }

    @Test func testValidationRejectsUnsupportedSchemaAndExternalColorAliases() throws {
        let base = Data(##"{"colors":{"primary":"#000000"}}"##.utf8)
        let module = Data(#"{"schemaVersion":2,"colors":{"secondary":"{primary}"}}"#.utf8)
        let issues = try ThemeValidation.validate(module, base: base)
        #expect(issues.contains { $0.contains("schemaVersion") })
        #expect(issues.contains { $0.contains("Unknown alias '{primary}'") })
    }
}
