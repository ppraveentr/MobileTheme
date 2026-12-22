//
//  ThemeJSONStructure.swift
//  ThemeCore
//
//  Created by Praveen Prabhakar on 16/09/22.
//

import Foundation

public struct ThemeJSONModel: Codable {
    public struct SemanticModel: Codable {
        public var shared: [String: String]?
        public var modes: [String: [String: String]]?

        /// Decodes either a shared token map or a map of mode-specific token maps.
        public init(from decoder: Decoder) throws {
            let container = try decoder.singleValueContainer()
            if let shared = try? container.decode([String: String].self) {
                self.shared = shared
                self.modes = nil
            } else {
                self.shared = nil
                self.modes = try container.decode([String: [String: String]].self)
            }
        }

        /// Encodes the semantic payload in the same shared-or-mode-specific shape it represents.
        public func encode(to encoder: Encoder) throws {
            var container = encoder.singleValueContainer()
            if let shared {
                try container.encode(shared)
            } else {
                try container.encode(modes ?? [:])
            }
        }
    }

    public struct FontModel: Codable {
        public var size: CGFloat?
        /// Based on ``Font/Weight``
        public var weight: String?
        /// Based on ``Font/TextStyle``
        public var styleName: String?
    }

    public struct ColorModel: Codable {
        public var light: String
        public var dark: String?
    }

    public struct UserStyleModel: Codable {
        public var forgroundColor: String?
        public var linkColor: String?
        public var font: String?
        public var background: StyleBackgroundReferenceModel?
        public var border: String?
        public var alignment: AlignmentModel?
    }

    public indirect enum StyleNode: Codable {
        case style(UserStyleModel)
        case group([String: StyleNode])

        /// Decodes a node as a style or recursively nested style group.
        public init(from decoder: Decoder) throws {
            let container = try decoder.singleValueContainer()
            let keyed = try decoder.container(keyedBy: StyleKey.self)
            if Self.isGroup(keyed) {
                self = .group(try container.decode([String: StyleNode].self))
            } else {
                self = .style(try container.decode(UserStyleModel.self))
            }
        }

        private struct StyleKey: CodingKey {
            let stringValue: String
            let intValue: Int? = nil
            init?(stringValue: String) { self.stringValue = stringValue }
            init?(intValue: Int) { return nil }
        }

        private static let styleKeys: Set<String> = ["forgroundColor", "linkColor", "font", "background", "border", "alignment"]
        private static let backgroundKeys: Set<String> = ["color", "ignoringSafeArea", "gradient"]

        /// Distinguishes groups named like style properties by inspecting their nested keys.
        /// A group can be named like a style property; inspect nested keys before choosing a case.
        private static func isGroup(_ container: KeyedDecodingContainer<StyleKey>) -> Bool {
            let keys = container.allKeys
            let children = keys.compactMap { try? container.nestedContainer(keyedBy: StyleKey.self, forKey: $0) }
            guard children.count == keys.count else { return false }
            guard Set(keys.map(\.stringValue)).isSubset(of: styleKeys) else { return true }
            return zip(keys, children).contains { key, child in
                if key.stringValue == "background", Set(child.allKeys.map(\.stringValue)).isSubset(of: backgroundKeys) {
                    return child.allKeys.contains { key in
                        guard let nested = try? child.nestedContainer(keyedBy: StyleKey.self, forKey: key) else { return false }
                        return containsStyle(nested)
                    }
                }
                return isGroup(child) || Set(child.allKeys.map(\.stringValue)).isSubset(of: styleKeys)
            }
        }

        /// Checks nested containers for a style-shaped value.
        private static func containsStyle(_ container: KeyedDecodingContainer<StyleKey>) -> Bool {
            let keys = container.allKeys
            if !keys.isEmpty && Set(keys.map(\.stringValue)).isSubset(of: styleKeys) {
                return true
            }
            return keys.contains { key in
                guard let child = try? container.nestedContainer(keyedBy: StyleKey.self, forKey: key) else { return false }
                return containsStyle(child)
            }
        }

        /// Encodes the node using its original style or group shape.
        public func encode(to encoder: Encoder) throws {
            var container = encoder.singleValueContainer()
            switch self {
            case let .style(style):
                try container.encode(style)
            case let .group(group):
                try container.encode(group)
            }
        }
    }

    public struct StyleBackgroundReferenceModel: Codable {
        public var token: String?
        public var value: BackgroundModel?

        init(token: String) {
            self.token = token
            self.value = nil
        }

        init(value: BackgroundModel) {
            self.token = nil
            self.value = value
        }

        /// Decodes a background reference as either a token name or an inline definition.
        public init(from decoder: Decoder) throws {
            let container = try decoder.singleValueContainer()
            if let token = try? container.decode(String.self) {
                self.init(token: token)
                return
            }
            self.init(value: try container.decode(BackgroundModel.self))
        }

        /// Encodes the active token or inline background representation.
        public func encode(to encoder: Encoder) throws {
            var container = encoder.singleValueContainer()
            if let token {
                try container.encode(token)
                return
            }
            if let value {
                try container.encode(value)
            }
        }
    }

    public struct BackgroundModel: Codable {
        public var color: String?
        public var ignoringSafeArea: Bool?
        public var gradient: GradientModel?
    }

    public struct GradientModel: Codable {
        public var colors: [String]
        public var locations: [CGFloat]?
    }

    public struct BorderModel: Codable {
        public var radius: [CGFloat]?
        public var thickness: CGFloat?
        public var color: String?
        public var shadow: ShadowModel?
    }

    public struct ShadowModel: Codable {
        public var color: String?
        public var radius: CGFloat?
        public var offsetX: CGFloat?
        public var offsetY: CGFloat?

        enum CodingKeys: String, CodingKey {
            case color, radius
            case offsetX = "x"
            case offsetY = "y"
        }
    }

    public enum AlignmentModel: String, Codable {
        case left, center, right
    }

    public var version: String?
    public var schemaVersion: Int?
    public var themeId: String?
    public var namespace: String?
    public var palettes: [String: [String: [String: String]]]?
    public var semantic: SemanticModel?
    public var semanticOverrides: [String: [String: String]]?
    public var colors: [String: String]?
    public var backgrounds: [String: BackgroundModel]?
    public var borders: [String: BorderModel]?
    public var fonts: [String: FontModel]?
    public var styles: [String: StyleNode]?
}

public extension ThemeJSONModel {
    /// Flattens nested style groups into dot-separated style identifiers.
    func flattenedStyles() -> [String: UserStyleModel] {
        flatten(nodes: styles ?? [:], parentKey: nil)
    }

    /// Recursively composes child keys and collects terminal style definitions.
    private func flatten(
        nodes: [String: StyleNode],
        parentKey: String?
    ) -> [String: UserStyleModel] {
        var flattened = [String: UserStyleModel]()
        for (key, node) in nodes {
            let composedKey = parentKey.map { "\($0).\(key)" } ?? key
            switch node {
            case let .style(style):
                flattened[composedKey] = style
            case let .group(children):
                let childStyles = flatten(nodes: children, parentKey: composedKey)
                childStyles.forEach { flattened[$0.key] = $0.value }
            }
        }
        return flattened
    }
}
