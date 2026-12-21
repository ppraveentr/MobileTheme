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
