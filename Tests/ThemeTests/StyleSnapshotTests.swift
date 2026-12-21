import CryptoKit
import SwiftUI
import Testing
@testable import Theme

extension SharedThemeTests {
    @Suite
    @MainActor
    struct StyleSnapshotTests {
        @Test func testMarkdownLinkUsesThemeTintForBothColorSchemes() throws {
            let light = try renderedLinkColorCounts(scheme: .light)
            let dark = try renderedLinkColorCounts(scheme: .dark)
            #expect(light.red > light.blue, "Light mode should render the link in red")
            #expect(dark.blue > dark.red, "Dark mode should render the link in blue")
            #expect(light.black > 0, "The surrounding text should keep its foreground color")
            #expect(dark.black > 0, "The surrounding text should keep its foreground color")
        }

        private func renderedLinkColorCounts(scheme: ColorScheme) throws -> (red: Int, blue: Int, black: Int) {
            let view = Text("Read [terms](https://example.com)")
                .font(.system(size: 30))
                .foregroundColor(.black)
                .modifier(LinkTintModifier(color: Appearance(.red, dark: .blue)))
                .environment(\.colorScheme, scheme)
            let renderer = ImageRenderer(content: view)
            renderer.scale = 1
            let image = try #require(renderer.cgImage)
            var pixels = [UInt8](repeating: 0, count: image.width * image.height * 4)
            try pixels.withUnsafeMutableBytes { buffer in
                let context = try #require(CGContext(
                    data: buffer.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8,
                    bytesPerRow: image.width * 4, space: CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                ))
                context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
            }
            var red = 0
            var blue = 0
            var black = 0
            for index in stride(from: 0, to: pixels.count, by: 4) {
                if Int(pixels[index]) > Int(pixels[index + 2]) + 20 { red += 1 }
                if Int(pixels[index + 2]) > Int(pixels[index]) + 20 { blue += 1 }
                if pixels[index + 3] > 128 && pixels[index] < 20 && pixels[index + 1] < 20
                    && pixels[index + 2] < 20 {
                    black += 1
                }
            }
            return (red, blue, black)
        }

        @Test func testBorderShadowRendersOutsideCardWithAndWithoutStroke() throws {
            let json = """
            {
                "colors": { "shadow": "#FF000000,,#FFFFFFFF", "border": "#00FF00" },
                "borders": {
                    "plain": { "radius": [8, 8, 8, 8], "shadow": { "color": "shadow", "radius": 6, "x": 2, "y": 3 } },
                    "outlined": { "color": "border", "radius": [8, 8, 8, 8], "shadow": { "color": "shadow", "radius": 6, "x": 2, "y": 3 } }
                }
            }
            """
            let model = try ThemeModel.generateModel(Data(json.utf8))
            for key in ["plain", "outlined"] {
                let border = try #require(model.borders[key])
                #expect(border.shadow?.color?.dark != nil)
                var withoutShadow = border
                withoutShadow.shadow = nil
                for scheme in [ColorScheme.light, .dark] {
                    let baseline = try outsideCardAlpha(border: withoutShadow, scheme: scheme)
                    let withShadow = try outsideCardAlpha(border: border, scheme: scheme)
                    #expect(withShadow > baseline, "\(key) shadow should render in \(scheme) mode")
                }
            }
        }

        private func outsideCardAlpha(border: ThemeModel.StyleBorder, scheme: ColorScheme) throws -> Int {
            let view = Color.blue
                .frame(width: 40, height: 40)
                .theme(border)
                .padding(20)
                .environment(\.colorScheme, scheme)
            let renderer = ImageRenderer(content: view)
            renderer.scale = 1
            let image = try #require(renderer.cgImage)
            #expect(image.width == 80)
            #expect(image.height == 80)
            var pixels = [UInt8](repeating: 0, count: image.width * image.height * 4)
            try pixels.withUnsafeMutableBytes { buffer in
                let context = try #require(CGContext(
                    data: buffer.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8,
                    bytesPerRow: image.width * 4, space: CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                ))
                context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
            }
            return (0..<image.height).reduce(0) { total, rowIndex in
                total + (0..<image.width).reduce(0) { row, columnIndex in
                    let outside = columnIndex < 18 || columnIndex >= 62 || rowIndex < 18 || rowIndex >= 62
                    return row + (outside ? Int(pixels[(rowIndex * image.width + columnIndex) * 4 + 3]) : 0)
                }
            }
        }

        @Test func testStyledViewSnapshotHashLightMode() async throws {
            try await ThemesManager.setupApplicationTheme(Self.snapshotThemeData())
            let imageData = try renderSnapshot(colorScheme: .light)
            assertSnapshotHash(
                imageData,
                expected: [
                    "b1cd46af20d1528b5e8663b582b77272e0275ff45f6ae00e2cd5355bb846bb13", // swift test
                    "2d7e7732f5638e0fa5a189c978678b92834c246ff4c80b32f68688095dfe05a0", // xcodebuild test plan
                    "94d98c850ceb909204fa9b276b90d05692a2571eddb47bd13102145d94fd2c2c"
                ]
            )
        }

        @Test func testStyledViewSnapshotHashDarkMode() async throws {
            try await ThemesManager.setupApplicationTheme(Self.snapshotThemeData())
            let imageData = try renderSnapshot(colorScheme: .dark)
            assertSnapshotHash(
                imageData,
                expected: [
                    "c8a8df864fc7056ef01a7b46ee7a98b21eb9b9dc0f17a1fd1ddee85060934076", // swift test
                    "db535ff7e26258d06b9f5bc377045913da9bec6d411bdbf0aff83a87380b45cc", // xcodebuild test plan
                    "61ce39592dfc39a927282a1023c10f93a2b2c9a3acfa139d8c3a443d871e8ab4"
                ]
            )
        }

        private func renderSnapshot(colorScheme: ColorScheme) throws -> Data {
            let view = VStack(alignment: .leading, spacing: 12) {
                Text("Primary")
                    .padding()
                    .style(
                        StyleScope(styleID: ThemeStyleID("Label.Primary")),
                        semanticColor: ColorID("textNeutral")
                    )
                Text("Base")
                    .style(StyleScope(styleID: ThemeStyleID("Label.Base")))
            }
            .padding()
            .frame(width: 320, height: 180, alignment: .topLeading)
            .environment(\.colorScheme, colorScheme)

            let renderer = ImageRenderer(content: view)
            renderer.scale = 1

            #if canImport(UIKit)
            guard let pngData = renderer.uiImage?.pngData() else {
                Issue.record("Failed to render UIImage snapshot.")
                throw SnapshotError.renderFailed
            }
            return pngData
            #elseif canImport(AppKit)
            guard let image = renderer.nsImage else {
                Issue.record("Failed to render NSImage snapshot.")
                throw SnapshotError.renderFailed
            }
            guard
                let tiffData = image.tiffRepresentation,
                let bitmap = NSBitmapImageRep(data: tiffData),
                let pngData = bitmap.representation(using: .png, properties: [:])
            else {
                Issue.record("Failed to convert NSImage snapshot to PNG data.")
                throw SnapshotError.renderFailed
            }
            return pngData
            #else
            Issue.record("Snapshot rendering is unsupported on this platform.")
            throw SnapshotError.unsupportedPlatform
            #endif
        }

        private func sha256Hex(_ data: Data) -> String {
            SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        }

        private func assertSnapshotHash(_ imageData: Data, expected: Set<String>) {
            let hash = sha256Hex(imageData)
            #expect(expected.contains(hash), "Unexpected snapshot hash: \(hash)")
        }

        private static func snapshotThemeData() -> Data {
            let json = """
            {
                "schemaVersion": 1,
                "themeId": "snapshot-test",
                "palettes": {
                    "light": {
                        "neutral": { "0": "#FFFFFF", "50": "#F0F2F5", "900": "#000000" },
                        "brand": { "600": "#2673DD" },
                        "status": { "success": "#44CC77" },
                        "accent": { "100": "#F9DAE0" }
                    },
                    "dark": {
                        "neutral": { "0": "#FFFFFF", "50": "#222222", "900": "#121212" },
                        "brand": { "600": "#EE2C4A" },
                        "status": { "success": "#309053" },
                        "accent": { "100": "#EC455B" }
                    }
                },
                "semantic": {
                    "light": {
                        "surfaceSelected": "{palette.accent.100}",
                        "textNeutral": "{palette.neutral.900}",
                        "borderSuccess": "{palette.status.success}"
                    },
                    "dark": {
                        "surfaceSelected": "{palette.accent.100}",
                        "textNeutral": "{palette.neutral.0}",
                        "borderSuccess": "{palette.status.success}"
                    }
                },
                "fonts": { "title": { "styleName": "title" } },
                "borders": {
                    "cardSuccess": {
                        "color": "borderSuccess",
                        "radius": [10, 0, 0, 10],
                        "thickness": 2
                    }
                },
                "styles": {
                    "Label.Base": { "font": "title" },
                    "Label.Primary": {
                        "font": "title",
                        "border": "cardSuccess",
                        "background": { "color": "surfaceSelected" }
                    }
                }
            }
            """
            return Data(json.utf8)
        }
    }
}

private enum SnapshotError: Error {
    case renderFailed
    case unsupportedPlatform
}
