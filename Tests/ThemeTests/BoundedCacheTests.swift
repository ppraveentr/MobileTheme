//
//  BoundedCacheTests.swift
//  UnitTest
//

import SwiftUI
import Testing
@testable import Theme

@Suite
struct BoundedCacheTests {
    @Test func testEvictsLeastRecentlyUsed() {
        var cache = BoundedCache<String, Int>(capacity: 2)
        cache.insert(1, for: "a")
        cache.insert(2, for: "b")
        _ = cache.value(for: "a")
        cache.insert(3, for: "c")
        #expect(cache.count == 2)
        #expect(cache.value(for: "b") == nil)
        #expect(cache.value(for: "a") == 1)
    }

    @Test func testRemoveWhere() {
        var cache = BoundedCache<String, Int>(capacity: 4)
        cache.insert(1, for: "account.x")
        cache.insert(2, for: "base")
        cache.removeAll { $0.hasPrefix("account.") }
        #expect(cache.value(for: "account.x") == nil)
        #expect(cache.value(for: "base") == 2)
    }
}

@Suite
struct IsolatedManagerTests {
    private let base = Data("""
    {"fonts":{"title":{"styleName":"title"}},"styles":{"Label":{"font":"title"}}}
    """.utf8)
    private let module = Data(#"{"styles":{"Card":{"font":"title"}}}"#.utf8)

    @Test func testThemeUpdatesAfterSetupAndRegistration() async throws {
        let manager = ThemesManager()
        let updates = await manager.themeUpdates()
        var iterator = updates.makeAsyncIterator()

        #expect(await iterator.next() != nil)
        #expect(await manager.resolvedStyle(styleID: "Label", foregroundColorID: nil) == nil)

        try await manager.setup(base)
        #expect(await iterator.next() != nil)
        #expect(await manager.resolvedStyle(styleID: "Label", foregroundColorID: nil) != nil)

        try await manager.register(namespace: "account", themeData: module)
        #expect(await iterator.next() != nil)
        #expect(await manager.resolvedStyle(styleID: "account.Card", foregroundColorID: nil) != nil)

        try await manager.setup(base)
        #expect(await iterator.next() != nil)
        #expect(await manager.resolvedStyle(styleID: "account.Card", foregroundColorID: nil) == nil)
    }

    @Test func testManagersAreIsolated() async throws {
        let first = ThemesManager()
        let second = ThemesManager()
        try await first.setup(base)
        let inFirst = await first.resolvedStyle(styleID: "Label", foregroundColorID: nil)
        let inSecond = await second.resolvedStyle(styleID: "Label", foregroundColorID: nil)
        #expect(inFirst != nil)
        #expect(inSecond == nil)
    }

    @Test func testFailedRegisterLeavesThemeUntouched() async throws {
        let manager = ThemesManager()
        try await manager.setup(base)
        let initialModule = ##"{"colors":{"link":"#112233"},"styles":{"Card":{"linkColor":"link"}}}"##
        let conflictingModule = ##"""
        {"colors":{"link":"#FF0000"},
         "styles":{"Card":{"linkColor":"link"},"Other":{"linkColor":"link"}}}
        """##
        try await manager.register(namespace: "account", themeData: Data(initialModule.utf8))
        let registered = await manager.resolvedStyle(styleID: "account.Card", foregroundColorID: nil)
        #expect(registered?.linkColor?.value(.light) == Color(hex: "#112233"))

        await #expect(throws: ThemeMergeError.duplicateStyle("account.Card")) {
            try await manager.register(namespace: "account", themeData: Data(conflictingModule.utf8))
        }
        let label = await manager.resolvedStyle(
            styleID: "Label", foregroundColorID: nil, linkColorID: "account.link"
        )
        let card = await manager.resolvedStyle(styleID: "account.Card", foregroundColorID: nil)
        let other = await manager.resolvedStyle(styleID: "account.Other", foregroundColorID: nil)
        #expect(label?.linkColor?.value(.light) == Color(hex: "#112233"))
        #expect(card?.linkColor?.value(.light) == Color(hex: "#112233"))
        #expect(other == nil)
    }

    @Test func testInvalidModuleLeavesThemeUntouched() async throws {
        let manager = ThemesManager()
        try await manager.setup(base)
        let invalidModule = ##"{"colors":{"link":"#FF0000"},"styles":{"Card":{"linkColor":"missing"}}}"##

        await #expect(throws: ThemeResolutionError.missingToken("missing")) {
            try await manager.register(namespace: "account", themeData: Data(invalidModule.utf8))
        }

        let label = await manager.resolvedStyle(styleID: "Label", foregroundColorID: nil, linkColorID: "account.link")
        #expect(label != nil)
        #expect(label?.linkColor?.value(.light) == nil)
        #expect(await manager.resolvedStyle(styleID: "account.Card", foregroundColorID: nil) == nil)
    }

    @Test func testModuleNamespaceAndColorOverrideCache() async throws {
        let manager = ThemesManager()
        let base = ##"{"colors":{"defaultLink":"#0000FF"},"styles":{"Label":{"linkColor":"defaultLink"}}}"##
        let module = ##"{"namespace":"account","colors":{"link":"#FF0000"}}"##
        try await manager.setup(Data(base.utf8))
        let before = await manager.resolvedStyle(
            styleID: "Label", foregroundColorID: nil, linkColorID: "account.link"
        )
        #expect(before?.linkColor?.value(.light) == Color(hex: "#0000FF"))

        try await manager.register(namespace: "", themeData: Data(module.utf8))
        let after = await manager.resolvedStyle(
            styleID: "Label", foregroundColorID: nil, linkColorID: "account.link"
        )
        #expect(after?.linkColor?.value(.light) == Color(hex: "#FF0000"))
    }

    @Test func testExplicitModuleNamespaceOverridesJSONNamespace() async throws {
        let manager = ThemesManager()
        try await manager.setup(base)
        let module = Data(#"{"namespace":"json","styles":{"Card":{"font":"title"}}}"#.utf8)
        try await manager.register(namespace: "explicit", themeData: module)
        let explicit = await manager.resolvedStyle(styleID: "explicit.Card", foregroundColorID: nil)
        let json = await manager.resolvedStyle(styleID: "json.Card", foregroundColorID: nil)
        #expect(explicit != nil)
        #expect(json == nil)
    }
}
