//
//  ThemeValidator.swift
//  ThemeCore
//

import Foundation

/// A single problem found while statically validating a theme payload.
public struct ThemeValidationIssue: Equatable, CustomStringConvertible {
    public enum Kind: String {
        case missingToken
        case cyclicAlias
        case missingMode
        case modeMismatch
        case unknownSemanticOverride
        case unsupportedSchemaVersion
        case invalidColor
    }

    public let kind: Kind
    /// Where the problem was found, e.g. `styles.Label.Primary.font`.
    public let location: String
    public let message: String

    public var description: String { "[\(kind.rawValue)] \(location): \(message)" }
}

/// Statically validates a theme payload and reports *all* problems at once,
/// so CI/build tooling can fail early instead of at first runtime lookup.
public struct ThemeValidator {
    /// Token names a module may reference but does not define itself
    /// (published base/semantic tokens), keyed by kind.
    public struct ExternalTokens {
        public var colors = Set<String>()
        public var backgrounds = Set<String>()
        public var borders = Set<String>()
        public var fonts = Set<String>()
        public init() {}
    }

    private let modes = ThemeMode.allCases.map(\.rawValue)

    public init() {}

    /// Collects token names a module can reference when validated against this payload.
    /// This does not report validation issues in the supplied payload.
    public func publishedTokens(of payload: ThemeJSONModel) -> ExternalTokens {
        var ignored = [ThemeValidationIssue]()
        var tokens = ExternalTokens()
        collectColorTokens(payload, issues: &ignored).values.forEach { tokens.colors.formUnion($0.keys) }
        tokens.backgrounds = Set(payload.backgrounds?.keys ?? [:].keys)
        tokens.borders = Set(payload.borders?.keys ?? [:].keys)
        tokens.fonts = Set(payload.fonts?.keys ?? [:].keys)
        return tokens
    }

    /// Returns semantic and reference issues, sorted by description.
    /// - Parameters:
    ///   - payload: Decoded theme to validate.
    ///   - external: Base tokens that may satisfy module references.
    public func validate(_ payload: ThemeJSONModel, external: ExternalTokens = .init()) -> [ThemeValidationIssue] {
        var issues = [ThemeValidationIssue]()
        if let version = payload.schemaVersion, version != 1 {
            issues.append(.init(
                kind: .unsupportedSchemaVersion,
                location: "schemaVersion",
                message: "Unsupported schema version '\(version)'."
            ))
        }
        let semanticNames = Set(payload.semantic?.shared?.keys ?? [:].keys)
            .union(payload.semantic?.modes?.values.flatMap(\.keys) ?? [])
        for (mode, overrides) in payload.semanticOverrides ?? [:] {
            for name in overrides.keys where !semanticNames.contains(name) {
                issues.append(.init(
                    kind: .unknownSemanticOverride,
                    location: "semanticOverrides.\(mode).\(name)",
                    message: "Semantic override references undeclared token '\(name)'."
                ))
            }
        }
        let colorTokensByMode = collectColorTokens(payload, issues: &issues)

        var knownColors = external.colors
        colorTokensByMode.values.forEach { knownColors.formUnion($0.keys) }

        for (mode, tokens) in colorTokensByMode {
            issues += aliasIssues(tokens, mode: mode)
        }
        issues += modeParityIssues(colorTokensByMode)
        issues += referenceIssues(payload, knownColors: knownColors, external: external)
        return issues.sorted { $0.description < $1.description }
    }

    /// Builds the effective color-token map for each mode, recording absent palettes and semantics.
    private func collectColorTokens(
        _ payload: ThemeJSONModel,
        issues: inout [ThemeValidationIssue]
    ) -> [String: [String: String]] {
        var result = [String: [String: String]]()
        for mode in modes {
            var tokens = payload.colors ?? [:]
            collectPaletteTokens(payload, mode: mode, tokens: &tokens, issues: &issues)
            if let semantic = payload.semantic {
                if let shared = semantic.shared {
                    shared.forEach { tokens[$0] = $1 }
                } else if let modeSemantic = semantic.modes?[mode] {
                    modeSemantic.forEach { tokens[$0] = $1 }
                } else {
                    issues.append(.init(kind: .missingMode, location: "semantic", message: "No semantic set for mode '\(mode)'."))
                }
            }
            payload.semanticOverrides?[mode]?.forEach { tokens[$0] = $1 }
            result[mode] = tokens
        }
        return result
    }

    /// Flattens one mode's palette into qualified color-token names.
    private func collectPaletteTokens(
        _ payload: ThemeJSONModel,
        mode: String,
        tokens: inout [String: String],
        issues: inout [ThemeValidationIssue]
    ) {
        guard let palettes = payload.palettes else { return }
        guard let modePalette = palettes[mode] else {
            issues.append(.init(kind: .missingMode, location: "palettes", message: "No palette for mode '\(mode)'."))
            return
        }
        for (name, scale) in modePalette {
            for (step, value) in scale { tokens["palette.\(name).\(step)"] = value }
        }
    }

    /// Follows every alias and reports cycles, missing references, and invalid terminal colors.
    private func aliasIssues(_ tokens: [String: String], mode: String) -> [ThemeValidationIssue] {
        var issues = [ThemeValidationIssue]()
        for (key, value) in tokens {
            var seen: Set<String> = [key]
            var current = value
            var aliasFailed = false
            while let alias = Self.aliasName(from: current) {
                if seen.contains(alias) {
                    issues.append(.init(kind: .cyclicAlias, location: "\(mode).\(key)", message: "Alias cycle through '\(alias)'."))
                    aliasFailed = true
                    break
                }
                seen.insert(alias)
                guard let next = tokens[alias] else {
                    issues.append(.init(kind: .missingToken, location: "\(mode).\(key)", message: "Unknown alias '{\(alias)}'."))
                    aliasFailed = true
                    break
                }
                current = next
            }
            if !aliasFailed && !Self.isColorValue(current) {
                issues.append(.init(kind: .invalidColor, location: "\(mode).\(key)", message: "Invalid color value '\(current)'."))
            }
        }
        return issues
    }

    /// Returns whether a literal is a supported hexadecimal color or light/dark pair.
    public static func isColorValue(_ value: String) -> Bool {
        guard value.hasPrefix("#") else { return false }
        let colors = value.components(separatedBy: ",,")
        guard (1...2).contains(colors.count) else { return false }
        return colors.allSatisfy { color in
            let hex = color.hasPrefix("#") ? color.dropFirst() : color[...]
            return [3, 6, 8].contains(hex.count) && hex.allSatisfy { $0.isASCII && $0.isHexDigit }
        }
    }

    /// Reports semantic tokens that are missing from any declared mode.
    private func modeParityIssues(_ byMode: [String: [String: String]]) -> [ThemeValidationIssue] {
        let allKeys = Set(byMode.values.flatMap(\.keys)).filter { !$0.hasPrefix("palette.") }
        var issues = [ThemeValidationIssue]()
        for mode in byMode.keys {
            for key in allKeys.subtracting(byMode[mode]?.keys ?? [:].keys) {
                issues.append(.init(kind: .modeMismatch, location: key, message: "Token is not defined for mode '\(mode)'."))
            }
        }
        return issues
    }

    /// Checks component-style references against local and externally published tokens.
    private func referenceIssues(
        _ payload: ThemeJSONModel,
        knownColors: Set<String>,
        external: ExternalTokens
    ) -> [ThemeValidationIssue] {
        var issues = [ThemeValidationIssue]()
        let backgrounds = Set(payload.backgrounds?.keys ?? [:].keys).union(external.backgrounds)
        let borders = Set(payload.borders?.keys ?? [:].keys).union(external.borders)
        let fonts = Set(payload.fonts?.keys ?? [:].keys).union(external.fonts)

        func check(_ name: String?, in set: Set<String>, kind: String, at location: String) {
            guard let name, !set.contains(name) else { return }
            issues.append(.init(kind: .missingToken, location: location, message: "Unknown \(kind) token '\(name)'."))
        }

        func checkColor(_ name: String?, at location: String) {
            guard let name, !knownColors.contains(name) else { return }
            if name.hasPrefix("#") {
                if !Self.isColorValue(name) {
                    issues.append(.init(kind: .invalidColor, location: location, message: "Invalid color value '\(name)'."))
                }
                return
            }
            check(name, in: knownColors, kind: "color", at: location)
        }

        for (key, background) in payload.backgrounds ?? [:] {
            check(background.color, in: knownColors, kind: "color", at: "backgrounds.\(key).color")
            background.gradient?.colors.forEach {
                checkColor($0, at: "backgrounds.\(key).gradient")
            }
        }
        for (key, border) in payload.borders ?? [:] {
            check(border.color, in: knownColors, kind: "color", at: "borders.\(key).color")
            check(border.shadow?.color, in: knownColors, kind: "color", at: "borders.\(key).shadow.color")
        }
        for (key, style) in payload.flattenedStyles() {
            let base = "styles.\(key)"
            check(style.forgroundColor, in: knownColors, kind: "color", at: "\(base).forgroundColor")
            check(style.linkColor, in: knownColors, kind: "color", at: "\(base).linkColor")
            check(style.font, in: fonts, kind: "font", at: "\(base).font")
            check(style.border, in: borders, kind: "border", at: "\(base).border")
            check(style.background?.token, in: backgrounds, kind: "background", at: "\(base).background")
            check(style.background?.value?.color, in: knownColors, kind: "color", at: "\(base).background.color")
            style.background?.value?.gradient?.colors.forEach {
                checkColor($0, at: "\(base).background.gradient")
            }
        }
        return issues
    }

    /// Extracts a `{token}` reference while preserving literal color strings.
    private static func aliasName(from value: String) -> String? {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.hasPrefix("{"), trimmed.hasSuffix("}") else { return nil }
        return String(trimmed.dropFirst().dropLast())
    }
}
