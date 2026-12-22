//
//  ThemeStyleAPI.swift
//  Theme
//
//  Created by Praveen Prabhakar on 11/09/22.
//

import SwiftUI
import ThemeCore

public struct ThemeStyleID: RawRepresentable, Hashable, Sendable, ExpressibleByStringLiteral {
    public let rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    public init(_ rawValue: String) {
        self.rawValue = rawValue
    }

    public init(stringLiteral value: String) {
        self.rawValue = value
    }
}

public struct ColorID: RawRepresentable, Hashable, Sendable, ExpressibleByStringLiteral {
    public let rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    public init(_ rawValue: String) {
        self.rawValue = rawValue
    }

    public init(stringLiteral value: String) {
        self.rawValue = value
    }
}

extension ThemeStyleID {
    /// Appends a component-state suffix to form the runtime style key.
    func appendingState(_ viewState: ViewState) -> ThemeStyleID {
        ThemeStyleID("\(rawValue)\(viewState.value)")
    }
}

public struct StyleToken: Hashable, Sendable {
    public let styleID: ThemeStyleID
    public let foregroundColorID: ColorID?
    public let linkColorID: ColorID?

    public init(styleID: ThemeStyleID, foregroundColorID: ColorID? = nil, linkColorID: ColorID? = nil) {
        self.styleID = styleID
        self.foregroundColorID = foregroundColorID
        self.linkColorID = linkColorID
    }

    public init(_ styleID: ThemeStyleID, foregroundColorID: ColorID? = nil, linkColorID: ColorID? = nil) {
        self.init(styleID: styleID, foregroundColorID: foregroundColorID, linkColorID: linkColorID)
    }

    public init(_ rawValue: String, foregroundColorID: ColorID? = nil, linkColorID: ColorID? = nil) {
        self.init(styleID: .init(rawValue), foregroundColorID: foregroundColorID, linkColorID: linkColorID)
    }

    /// Returns a token with a link color override, preserving the foreground override.
    public func link(_ colorID: ColorID) -> StyleToken {
        StyleToken(styleID: styleID, foregroundColorID: foregroundColorID, linkColorID: colorID)
    }
}

public struct StyleScope: Hashable, Sendable {
    public let styleID: ThemeStyleID

    public init(styleID: ThemeStyleID) {
        self.styleID = styleID
    }

    public var style: StyleToken {
        StyleToken(styleID: styleID)
    }

    /// Selects this style with a foreground color override.
    public func foreground(_ foregroundColorID: ColorID) -> StyleToken {
        StyleToken(styleID: styleID, foregroundColorID: foregroundColorID)
    }
}

@dynamicMemberLookup
public struct StyleSelectionValue: Hashable, Sendable {
    public let semanticStyle: StyleScope
    public let semanticColor: ColorID?
    public let linkColor: ColorID?

    public init(_ semanticStyle: StyleScope, semanticColor: ColorID? = nil, linkColor: ColorID? = nil) {
        self.semanticStyle = semanticStyle
        self.semanticColor = semanticColor
        self.linkColor = linkColor
    }

    /// Returns a selection with a foreground override, preserving the link override.
    public func semanticColor(_ semanticColor: ColorID) -> StyleSelectionValue {
        StyleSelectionValue(semanticStyle, semanticColor: semanticColor, linkColor: linkColor)
    }

    /// Returns a selection with a link override, preserving the foreground override.
    public func link(_ colorID: ColorID) -> StyleSelectionValue {
        StyleSelectionValue(semanticStyle, semanticColor: semanticColor, linkColor: colorID)
    }

    /// Replaces the foreground override from a raw semantic color key.
    public func semanticColor(_ rawValue: String) -> StyleSelectionValue {
        semanticColor(ColorID(rawValue: rawValue))
    }

    public subscript(dynamicMember semanticColorMember: String) -> StyleSelectionValue {
        semanticColor(ColorID(rawValue: semanticColorMember))
    }
}

public protocol SemanticColor {
    init()
}

/// A generated color reference tied to a semantic color set.
public struct SemanticColorReference<Colors: SemanticColor> {
    public let colorID: ColorID

    public init(_ colorID: ColorID) {
        self.colorID = colorID
    }
}

@dynamicMemberLookup
public struct SemanticStyle<Colors: SemanticColor> {
    public let selection: StyleSelectionValue
    private let semanticColors = Colors()

    public init(selection: StyleSelectionValue) {
        self.selection = selection
    }

    /// Returns `Self` (rather than ``StyleSelectionValue``) so that a chained
    /// leading-dot expression like `.labelPrimary.textNeutral` still resolves
    /// through the generic `style<Colors>(_:)` view modifier overload.
    public subscript(dynamicMember keyPath: KeyPath<Colors, ColorID>) -> Self {
        Self(selection: selection.semanticColor(semanticColors[keyPath: keyPath]))
    }

    /// Applies a link color from the same semantic color set.
    public func link(_ color: SemanticColorReference<Colors>) -> Self {
        Self(selection: selection.link(color.colorID))
    }
}

public extension SemanticStyle {
    /// Builds a semantic style selection from a generated style identifier.
    static func style(_ styleID: ThemeStyleID) -> Self {
        Self(selection: StyleSelectionValue(StyleScope(styleID: styleID)))
    }

    /// Builds a semantic style selection from a raw style key.
    /// Generated `where Colors == ...` extensions use this to expose
    /// short-hand static members (for example `.labelBase`) so call sites
    /// can write `.style(.labelBase)` without a namespacing type prefix.
    static func style(_ rawValue: String) -> Self {
        Self(selection: StyleSelectionValue(StyleScope(styleID: ThemeStyleID(rawValue: rawValue))))
    }

    /// Builds a module-namespaced semantic style selection from a raw style key.
    static func style<Module: ThemeModuleProviding>(module: Module.Type, _ rawValue: String) -> Self {
        style(Module.namespaced(rawValue))
    }
}

@propertyWrapper
public struct StyleValue<Colors: SemanticColor>: Sendable {
    private let rawValue: String

    public init(_ rawValue: String) {
        self.rawValue = rawValue
    }

    public init<Module: ThemeModuleProviding>(module: Module.Type, _ rawValue: String) {
        self.rawValue = Module.namespaced(rawValue)
    }

    public init(wrappedValue: SemanticStyle<Colors>, _ rawValue: String) {
        self.rawValue = rawValue
    }

    /// Produces a semantic style that can chain generated color members.
    public var wrappedValue: SemanticStyle<Colors> {
        SemanticStyle(
            selection: StyleSelectionValue(
                StyleScope(styleID: ThemeStyleID(rawValue: rawValue))
            )
        )
    }
}

@propertyWrapper
public struct ColorValue: Sendable {
    private let rawValue: String

    public init(_ rawValue: String) {
        self.rawValue = rawValue
    }

    public init<Module: ThemeModuleProviding>(module: Module.Type, _ rawValue: String) {
        self.rawValue = Module.namespaced(rawValue)
    }

    public init(wrappedValue: ColorID, _ rawValue: String) {
        self.rawValue = rawValue
    }

    /// Produces the typed semantic color identifier represented by the wrapper.
    public var wrappedValue: ColorID {
        ColorID(rawValue: rawValue)
    }
}

public extension ThemeStyleID {
    /// Creates a style token with a foreground color override.
    subscript(_ foregroundColorID: ColorID) -> StyleToken {
        StyleToken(styleID: self, foregroundColorID: foregroundColorID)
    }

    /// Creates a style token with a foreground color override.
    func foreground(_ foregroundColorID: ColorID) -> StyleToken {
        StyleToken(styleID: self, foregroundColorID: foregroundColorID)
    }
}

public protocol ThemeModuleProviding {
    static var namespace: String { get }
    var themeData: Data { get }
}

/// A module provider whose namespace is read from its theme JSON payload.
public struct JSONThemeModuleProvider: ThemeModuleProviding {
    public static let namespace = ""
    public let themeData: Data

    public init(themeData: Data) {
        self.themeData = themeData
    }
}

public extension ThemeModuleProviding {
    var namespace: String { Self.namespace }

    /// Prefixes the module namespace unless the key is already qualified or the namespace is empty.
    static func namespaced(_ key: String) -> String {
        guard !namespace.isEmpty, !key.hasPrefix("\(namespace).") else { return key }
        return "\(namespace).\(key)"
    }
}
