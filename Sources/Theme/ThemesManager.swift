//
//  ThemesManager.swift
//  Themes
//
//  Created by Praveen Prabhakar on 03/09/22.
//

import Foundation
import os
import SwiftUI

public actor ThemesManager {
    public static let shared = ThemesManager()

    private var themeModel: ThemeModel?
    private var styleCache = BoundedCache<ResolvedStyleCacheKey, ThemeModel.UserStyle>(capacity: 512)
    private var themeVersion: UInt64 = 0
    private var updateContinuations: [UUID: AsyncStream<Void>.Continuation] = [:]

    /// Creates an isolated manager, e.g. for another brand, window, preview or test.
    /// - Parameter cacheCapacity: Maximum resolved styles to retain; must be positive.
    public init(cacheCapacity: Int = 512) {
        styleCache = BoundedCache(capacity: cacheCapacity)
    }

    /// Replaces the shared theme after the JSON has been validated and resolved.
    /// - Parameter jsonData: JSON-encoded application theme.
    /// - Throws: A validation or resolution error, leaving the current theme unchanged.
    public static func setupApplicationTheme(_ jsonData: Data) async throws {
        try await shared.setup(jsonData)
    }

    /// Replaces this manager's theme after validation and resolution succeed.
    /// - Parameter jsonData: JSON-encoded application theme.
    /// - Throws: A validation or resolution error, leaving the current theme unchanged.
    public func setup(_ jsonData: Data) throws {
        setThemeModel(try ThemeModel.generateModel(jsonData))
    }

    /// Registers a module in the shared manager.
    /// Module style IDs must use the same namespace as the registered module.
    /// - Parameter module: Provider of the namespace and JSON-encoded theme.
    /// - Throws: A validation, resolution, or duplicate-style error.
    public static func register(_ module: ThemeModuleProviding) async throws {
        try await shared.register(namespace: module.namespace, themeData: module.themeData)
    }

    /// Registers a module, resolving references against the current theme.
    ///
    /// The active theme remains unchanged if validation, resolution, or duplicate-style
    /// checking fails. An empty namespace falls back to the module's declared namespace.
    /// - Parameters:
    ///   - namespace: The prefix for registered tokens and styles.
    ///   - themeData: A JSON-encoded module theme.
    /// - Throws: A validation, resolution, or duplicate-style error.
    public func register(namespace: String, themeData: Data) throws {
        let currentModel = themeModel ?? ThemeModel()
        let moduleModel = try ThemeModel.generateModel(themeData, fallbackModel: currentModel)
        let namespace = namespace.isEmpty ? (moduleModel.namespace ?? namespace) : namespace
        try currentModel.merge(moduleModel, namespace: namespace)
        themeModel = currentModel
        let prefix = "\(namespace)."
        if namespace.isEmpty {
            styleCache.removeAll()
        } else {
            styleCache.removeAll {
                $0.styleID.hasPrefix(prefix)
                    || ($0.foregroundColorID?.hasPrefix(prefix) ?? false)
                    || ($0.linkColorID?.hasPrefix(prefix) ?? false)
            }
        }
        notifyThemeUpdate()
    }

    private func setThemeModel(_ model: ThemeModel) {
        themeVersion &+= 1
        styleCache.removeAll()
        themeModel = model
        notifyThemeUpdate()
    }

    /// Signals the current state immediately and buffers the latest successful theme update.
    func themeUpdates() -> AsyncStream<Void> {
        let id = UUID()
        let (stream, continuation) = AsyncStream<Void>.makeStream(bufferingPolicy: .bufferingNewest(1))
        updateContinuations[id] = continuation
        continuation.onTermination = { [weak self] _ in
            Task { await self?.removeUpdateContinuation(id) }
        }
        continuation.yield(())
        return stream
    }

    private func removeUpdateContinuation(_ id: UUID) {
        updateContinuations.removeValue(forKey: id)
    }

    /// Publishes a theme change to every active observer.
    private func notifyThemeUpdate() {
        for continuation in updateContinuations.values {
            continuation.yield(())
        }
    }
}

/// Extentions to get 'ColorSchemeValue' based on style name
extension ThemesManager {
    /// Returns a font from the shared theme registry.
    /// - Parameter name: Registered font token.
    static func font(_ name: String) async -> Font? {
        await shared.themeModel?.fonts[name]
    }

    /// Returns a style from the shared theme registry.
    /// - Parameter styleID: Typed style identifier generated from a theme payload.
    static func style(_ styleID: ThemeStyleID) async -> ThemeModel.UserStyle? {
        await shared.themeModel?.styles[styleID.rawValue]
    }

    /// Returns a mode-aware color from the shared theme registry.
    static func color(_ semanticColorID: ColorID) async -> Appearance<Color>? {
        await shared.themeModel?.colors[semanticColorID.rawValue]
    }

    /// Resolves and caches a shared-theme style with optional color overrides.
    static func resolvedStyle(
        styleID: ThemeStyleID,
        foregroundColorID: ColorID?,
        linkColorID: ColorID? = nil
    ) async -> ThemeModel.UserStyle? {
        await shared.resolvedStyle(styleID: styleID, foregroundColorID: foregroundColorID, linkColorID: linkColorID)
    }

    /// Returns a cached style or resolves it from the in-memory theme and optional color overrides.
    /// Missing styles are not cached.
    func resolvedStyle(
        styleID: ThemeStyleID,
        foregroundColorID: ColorID?,
        linkColorID: ColorID? = nil
    ) -> ThemeModel.UserStyle? {
        let key = ResolvedStyleCacheKey(
            themeVersion: themeVersion,
            styleID: styleID.rawValue,
            foregroundColorID: foregroundColorID?.rawValue,
            linkColorID: linkColorID?.rawValue
        )
        if let cached = styleCache.value(for: key) {
            return cached
        }

        var resolvedStyle = themeModel?.styles[styleID.rawValue]
        if let foregroundColorID, let semanticForegroundColor = themeModel?.colors[foregroundColorID.rawValue] {
            resolvedStyle?.forground = semanticForegroundColor
        }
        if let linkColorID {
            if let semanticLinkColor = themeModel?.colors[linkColorID.rawValue] {
                resolvedStyle?.linkColor = semanticLinkColor
            } else {
                Logger(subsystem: "MobileTheme", category: "Theme")
                    .error("Link color token not found: \(linkColorID.rawValue, privacy: .public)")
            }
        }

        if let resolvedStyle {
            styleCache.insert(resolvedStyle, for: key)
        }
        return resolvedStyle
    }
}

private struct ResolvedStyleCacheKey: Hashable {
    let themeVersion: UInt64
    let styleID: String
    let foregroundColorID: String?
    let linkColorID: String?
}
