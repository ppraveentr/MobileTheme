//
//  ThemeResolver.swift
//  Theme
//
//  Created by Praveen Prabhakar on 11/09/22.
//

import SwiftUI
import ThemeCore

enum ThemeResolutionError: LocalizedError, Equatable {
    case unsupportedSchemaVersion(Int)
    case missingPalette(String)
    case missingToken(String)
    case unknownSemanticOverride(String)
    case cyclicAlias(String)
    case invalidColor(String)

    var errorDescription: String? {
        switch self {
        case let .unsupportedSchemaVersion(version):
            return "Unsupported theme schema version: \(version)."
        case let .missingPalette(mode):
            return "Missing palette for theme mode: \(mode)."
        case let .missingToken(token):
            return "Missing theme token: \(token)."
        case let .unknownSemanticOverride(token):
            return "Semantic override references an undeclared semantic token: \(token)."
        case let .cyclicAlias(token):
            return "Theme token contains a cyclic alias: \(token)."
        case let .invalidColor(value):
            return "Invalid color value: \(value)."
        }
    }
}

protocol ThemeResolving {
    func resolve(_ payload: ThemeJSONModel, mode: ThemeMode, fallbackModel: ThemeModel?) throws -> ThemeModel
}

struct ThemeResolver: ThemeResolving {
    private let supportedSchemaVersion = 1

    /// Resolves a decoded payload into runtime values, using a base model for missing module tokens.
    func resolve(_ payload: ThemeJSONModel, mode: ThemeMode, fallbackModel: ThemeModel? = nil) throws -> ThemeModel {
        if let schemaVersion = payload.schemaVersion, schemaVersion != supportedSchemaVersion {
            throw ThemeResolutionError.unsupportedSchemaVersion(schemaVersion)
        }

        let model = ThemeModel()
        model.themeId = payload.themeId
        model.schemaVersion = payload.schemaVersion
        model.namespace = payload.namespace

        try validateSemanticOverrides(payload)
        let resolvedColors = try resolveColors(payload, mode: mode)
        resolvedColors.forEach { model.colors[$0.key] = $0.value }
        let lookup = ThemeModel.Lookup(primary: model, fallback: fallbackModel)

        for background in (payload.backgrounds ?? [:]).values {
            try validateGradient(background, lookup: lookup)
        }
        for style in payload.flattenedStyles().values {
            if let background = style.background?.value {
                try validateGradient(background, lookup: lookup)
            }
        }
        payload.backgrounds?.forEach {
            model.backgrounds[$0] = ThemeModel.StyleBackground.create($1, lookup: lookup)
        }
        payload.borders?.forEach {
            model.borders[$0] = ThemeModel.StyleBorder.create($1, lookup: lookup)
        }
        payload.fonts?.forEach { model.fonts[$0] = Font.style($1) }
        for (key, style) in payload.flattenedStyles() {
            if let linkColor = style.linkColor, lookup.color(linkColor) == nil {
                throw ThemeResolutionError.missingToken(linkColor)
            }
            model.styles[key] = ThemeModel.style(style, lookup: lookup)
        }
        return model
    }

    /// Verifies that every gradient color is a valid literal or resolvable token.
    private func validateGradient(_ background: ThemeJSONModel.BackgroundModel, lookup: ThemeModel.Lookup) throws {
        for color in background.gradient?.colors ?? [] where lookup.color(color) == nil {
            if color.hasPrefix("#") {
                guard ThemeValidator.isColorValue(color) else { throw ThemeResolutionError.invalidColor(color) }
                continue
            }
            throw ThemeResolutionError.missingToken(color)
        }
    }

    /// Rejects mode overrides that target semantic tokens absent from the shared contract.
    private func validateSemanticOverrides(_ payload: ThemeJSONModel) throws {
        guard let semanticOverrides = payload.semanticOverrides else { return }

        var semanticTokenNames = Set<String>()
        if let sharedSemantic = payload.semantic?.shared {
            semanticTokenNames.formUnion(sharedSemantic.keys)
        }
        payload.semantic?.modes?.values.forEach {
            semanticTokenNames.formUnion($0.keys)
        }

        for mode in semanticOverrides.keys.sorted() {
            guard let modeOverrides = semanticOverrides[mode] else { continue }
            for token in modeOverrides.keys.sorted() where !semanticTokenNames.contains(token) {
                throw ThemeResolutionError.unknownSemanticOverride(token)
            }
        }
    }

    /// Merges mode-specific token sources, resolves aliases, and converts values to colors.
    private func resolveColors(_ payload: ThemeJSONModel, mode: ThemeMode) throws -> [String: Appearance<Color>] {
        var tokens = payload.colors ?? [:]

        try mergePaletteColors(payload, mode: mode, tokens: &tokens)
        try mergeSemanticColors(payload, mode: mode, tokens: &tokens)

        if let modeOverrides = payload.semanticOverrides?[mode.rawValue] {
            tokens.merge(modeOverrides) { _, semanticValue in semanticValue }
        }

        var resolvedHexValues = [String: String]()
        for key in tokens.keys {
            resolvedHexValues[key] = try resolveToken(key, tokens: tokens, resolving: [])
        }

        var resolvedColors = [String: Appearance<Color>]()
        for (key, value) in resolvedHexValues {
            guard ThemeValidator.isColorValue(value), let color = Color.style(value) else {
                throw ThemeResolutionError.invalidColor(value)
            }
            resolvedColors[key] = color
        }
        return resolvedColors
    }

    /// Flattens a mode palette into fully qualified `palette.group.step` tokens.
    private func mergePaletteColors(
        _ payload: ThemeJSONModel,
        mode: ThemeMode,
        tokens: inout [String: String]
    ) throws {
        guard let palettes = payload.palettes else { return }
        guard let modePalette = palettes[mode.rawValue] else {
            throw ThemeResolutionError.missingPalette(mode.rawValue)
        }
        for (paletteName, scale) in modePalette {
            for (step, value) in scale {
                tokens["palette.\(paletteName).\(step)"] = value
            }
        }
    }

    /// Adds either shared semantics or the requested mode's semantic token map.
    private func mergeSemanticColors(
        _ payload: ThemeJSONModel,
        mode: ThemeMode,
        tokens: inout [String: String]
    ) throws {
        guard let semantic = payload.semantic else { return }
        if let sharedSemantic = semantic.shared {
            tokens.merge(sharedSemantic) { _, semanticValue in semanticValue }
        } else if let modeSemantic = semantic.modes?[mode.rawValue] {
            tokens.merge(modeSemantic) { _, semanticValue in semanticValue }
        } else if semantic.modes != nil {
            throw ThemeResolutionError.missingPalette(mode.rawValue)
        }
    }

    /// Recursively follows aliases while detecting missing tokens and cycles.
    private func resolveToken(_ key: String, tokens: [String: String], resolving: Set<String>) throws -> String {
        guard let value = tokens[key] else {
            throw ThemeResolutionError.missingToken(key)
        }

        guard let alias = Self.aliasName(from: value) else {
            return value
        }

        guard !resolving.contains(alias) else {
            throw ThemeResolutionError.cyclicAlias(alias)
        }

        var nextResolving = resolving
        nextResolving.insert(key)
        return try resolveToken(alias, tokens: tokens, resolving: nextResolving)
    }

    /// Extracts a trimmed `{token}` reference, returning `nil` for literal values.
    private static func aliasName(from value: String) -> String? {
        let trimmedValue = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedValue.hasPrefix("{"), trimmedValue.hasSuffix("}") else {
            return nil
        }
        return String(trimmedValue.dropFirst().dropLast())
    }
}
