//
//  ThemeSchemaValidator.swift
//  ThemeCore
//

import CoreFoundation
import Foundation

public struct ThemeSchemaError: LocalizedError, Equatable {
    public let issues: [String]

    public var errorDescription: String? {
        "Theme JSON failed schema validation:\n" + issues.map { "- \($0)" }.joined(separator: "\n")
    }
}

/// Validates the structure of every theme JSON payload (types and allowed keys)
/// before it is decoded. Mirrors `Resources/theme.schema.json`.
public final class ThemeSchemaValidator {
    private var issues = [String]()
    private typealias JSON = [String: Any]

    private static let rootKeys: Set<String> = [
        "$schema", "version", "schemaVersion", "themeId", "namespace", "palettes", "semantic",
        "semanticOverrides", "colors", "backgrounds", "borders", "fonts", "styles"
    ]
    private static let styleKeys: Set<String> = ["forgroundColor", "linkColor", "font", "background", "border", "alignment"]
    private static let backgroundKeys: Set<String> = ["color", "ignoringSafeArea", "gradient"]
    private static let alignments: Set<String> = ["left", "center", "right"]

    public init() {}

    /// Checks the JSON structure and allowed keys before decoding.
    /// - Throws: ``ThemeSchemaError`` containing the detected structural issues.
    public func validate(_ data: Data) throws {
        let object: Any
        do {
            object = try JSONSerialization.jsonObject(with: data)
        } catch {
            throw ThemeSchemaError(issues: ["$: not valid JSON (\(error.localizedDescription))"])
        }
        guard let root = object as? JSON else {
            throw ThemeSchemaError(issues: ["$: expected an object"])
        }
        issues = []
        validateRoot(root)
        if !issues.isEmpty { throw ThemeSchemaError(issues: issues.sorted()) }
    }

    /// Validates each supported root section and rejects unknown top-level keys.
    private func validateRoot(_ root: JSON) {
        checkKeys(root, allowed: Self.rootKeys, path: "$")
        string(root["version"], "$.version")
        string(root["themeId"], "$.themeId")
        string(root["namespace"], "$.namespace")
        integer(root["schemaVersion"], "$.schemaVersion")

        validatePalettes(root["palettes"])
        validateSemantic(root["semantic"])
        object(root["semanticOverrides"], "$.semanticOverrides") { modes in
            for (mode, tokens) in modes { stringMap(tokens, "$.semanticOverrides.\(mode)") }
        }
        stringMap(root["colors"], "$.colors")
        object(root["backgrounds"], "$.backgrounds") { items in
            for (name, value) in items { background(value, "$.backgrounds.\(name)") }
        }
        object(root["borders"], "$.borders") { items in
            for (name, value) in items { border(value, "$.borders.\(name)") }
        }
        object(root["fonts"], "$.fonts") { items in
            for (name, value) in items { font(value, "$.fonts.\(name)") }
        }
        object(root["styles"], "$.styles") { nodes in
            for (name, node) in nodes { styleNode(node, "$.styles.\(name)") }
        }
    }

    /// Validates palette mode, group, and string-token nesting.
    private func validatePalettes(_ value: Any?) {
        object(value, "$.palettes") { modes in
            for (mode, palette) in modes {
                object(palette, "$.palettes.\(mode)") { groups in
                    for (group, tokens) in groups {
                        stringMap(tokens, "$.palettes.\(mode).\(group)")
                    }
                }
            }
        }
    }

    /// Accepts either a shared semantic map or a mode-keyed semantic map.
    private func validateSemantic(_ value: Any?) {
        object(value, "$.semantic") { semantic in
            // Either a shared token map or a map of per-mode token maps.
            if semantic.values.allSatisfy({ $0 is String }) {
                return
            }
            for (mode, tokens) in semantic { stringMap(tokens, "$.semantic.\(mode)") }
        }
    }

    /// Validates the allowed font definition fields and their scalar types.
    private func font(_ value: Any, _ path: String) {
        object(value, path) { dict in
            checkKeys(dict, allowed: ["size", "weight", "styleName"], path: path)
            number(dict["size"], "\(path).size")
            string(dict["weight"], "\(path).weight")
            string(dict["styleName"], "\(path).styleName")
        }
    }

    /// Validates border geometry, color, and optional shadow fields.
    private func border(_ value: Any, _ path: String) {
        object(value, path) { dict in
            checkKeys(dict, allowed: ["radius", "thickness", "color", "shadow"], path: path)
            numberArray(dict["radius"], "\(path).radius")
            number(dict["thickness"], "\(path).thickness")
            string(dict["color"], "\(path).color")
            object(dict["shadow"], "\(path).shadow") { shadow in
                checkKeys(shadow, allowed: ["color", "radius", "x", "y"], path: "\(path).shadow")
                string(shadow["color"], "\(path).shadow.color")
                for key in ["radius", "x", "y"] { number(shadow[key], "\(path).shadow.\(key)") }
            }
        }
    }

    /// Validates background color, safe-area behavior, and gradient fields.
    private func background(_ value: Any, _ path: String) {
        object(value, path) { dict in
            checkKeys(dict, allowed: ["color", "ignoringSafeArea", "gradient"], path: path)
            string(dict["color"], "\(path).color")
            if let flag = dict["ignoringSafeArea"], !isBool(flag) {
                issues.append("\(path).ignoringSafeArea: expected a boolean")
            }
            gradient(dict["gradient"], "\(path).gradient")
        }
    }

    /// Validates gradient color and stop-location arrays.
    private func gradient(_ value: Any?, _ path: String) {
        object(value, path) { gradient in
            checkKeys(gradient, allowed: ["colors", "locations"], path: path)
            if let colors = gradient["colors"] {
                if let list = colors as? [Any], list.allSatisfy({ $0 is String }) {} else {
                    issues.append("\(path).colors: expected an array of strings")
                }
            } else {
                issues.append("\(path).colors: required")
            }
            numberArray(gradient["locations"], "\(path).locations")
        }
    }

    /// Recursively validates a style object or a group of nested styles.
    private func styleNode(_ value: Any, _ path: String) {
        guard let dict = value as? JSON else {
            issues.append("\(path): expected an object")
            return
        }
        if isStyleGroup(dict) {
            for (name, child) in dict { styleNode(child, "\(path).\(name)") }
            return
        }
        checkKeys(dict, allowed: Self.styleKeys, path: path)
        string(dict["forgroundColor"], "\(path).forgroundColor")
        string(dict["linkColor"], "\(path).linkColor")
        string(dict["font"], "\(path).font")
        string(dict["border"], "\(path).border")
        if let alignment = dict["alignment"] {
            if let text = alignment as? String, Self.alignments.contains(text) {} else {
                issues.append("\(path).alignment: expected one of \(Self.alignments.sorted())")
            }
        }
        if let bg = dict["background"], !(bg is String) {
            background(bg, "\(path).background")
        }
    }

    /// Distinguishes style groups from style objects even when property names are reused as group names.
    private func isStyleGroup(_ dict: JSON) -> Bool {
        guard dict.isEmpty || dict.values.allSatisfy({ $0 is JSON }) else { return false }
        guard Set(dict.keys).isSubset(of: Self.styleKeys) else { return true }
        return dict.contains { key, value in
            guard let child = value as? JSON else { return false }
            if key == "background", Set(child.keys).isSubset(of: Self.backgroundKeys) {
                return child.values.contains { value in
                    guard let nested = value as? JSON else { return false }
                    return containsStyleNode(nested)
                }
            }
            return isStyleGroup(child) || Set(child.keys).isSubset(of: Self.styleKeys)
        }
    }

    /// Returns whether a nested object contains a complete style-shaped node.
    private func containsStyleNode(_ dict: JSON) -> Bool {
        if !dict.isEmpty && Set(dict.keys).isSubset(of: Self.styleKeys) {
            return true
        }
        return dict.values.contains { value in
            guard let child = value as? JSON else { return false }
            return containsStyleNode(child)
        }
    }

    // MARK: Primitives

    /// Records any keys not included in a section's schema allowlist.
    private func checkKeys(_ dict: JSON, allowed: Set<String>, path: String) {
        for key in dict.keys where !allowed.contains(key) {
            issues.append("\(path).\(key): unknown key")
        }
    }

    private func object(_ value: Any?, _ path: String, _ body: (JSON) -> Void) {
        guard let value else { return }
        guard let dict = value as? JSON else {
            issues.append("\(path): expected an object")
            return
        }
        body(dict)
    }

    private func stringMap(_ value: Any?, _ path: String) {
        object(value, path) { dict in
            for (key, item) in dict where !(item is String) {
                issues.append("\(path).\(key): expected a string")
            }
        }
    }

    private func string(_ value: Any?, _ path: String) {
        if let value, !(value is String) { issues.append("\(path): expected a string") }
    }

    /// Distinguishes JSON booleans from numeric `NSNumber` values.
    private func isBool(_ value: Any) -> Bool {
        guard let number = value as? NSNumber else { return false }
        return CFGetTypeID(number) == CFBooleanGetTypeID()
    }

    private func number(_ value: Any?, _ path: String) {
        guard let value else { return }
        if isBool(value) || !(value is NSNumber) { issues.append("\(path): expected a number") }
    }

    private func integer(_ value: Any?, _ path: String) {
        guard let value else { return }
        if isBool(value) || (value as? NSNumber).map({ $0.doubleValue != $0.doubleValue.rounded() }) ?? true {
            issues.append("\(path): expected an integer")
        }
    }

    private func numberArray(_ value: Any?, _ path: String) {
        guard let value else { return }
        guard let list = value as? [Any], list.allSatisfy({ $0 is NSNumber && !isBool($0) }) else {
            issues.append("\(path): expected an array of numbers")
            return
        }
    }
}
