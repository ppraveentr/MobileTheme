[![Platform](http://img.shields.io/badge/platform-ios-blue.svg?style=flat)](https://developer.apple.com/iphone/index.action)
[![Language](http://img.shields.io/badge/language-SwiftUI-brightgreen.svg?style=flat)](https://developer.apple.com/xcode/swiftui)
[![Swift Package Manager](https://img.shields.io/badge/Swift_Package_Manager-compatible-orange?style=flat-square)](https://img.shields.io/badge/Swift_Package_Manager-compatible-orange?style=flat-square)
![GitHub release (latest by date)](https://img.shields.io/github/v/release/ppraveentr/MobileTheme)

[![Build Status](https://github.com/ppraveentr/MobileTheme/actions/workflows/on-push.yml/badge.svg)](https://github.com/ppraveentr/MobileTheme/actions/workflows/on-push.yml)
[![Quality Gate Status](https://sonarcloud.io/api/project_badges/measure?project=ppraveentr_MobileTheme&metric=alert_status)](https://sonarcloud.io/project/overview?id=ppraveentr_MobileTheme)


# MobileTheme

A way to organize and manage style across the application dynamically (dark and light mode).

### Usage
App styles are defined through a JSON theme file and loaded once at launch.

#### Sample - Theme.json
```json
{
    "schemaVersion": 1,
    "themeId": "example-default",
    "palettes": {
        "light": {
            "neutral": { "0": "#FFFFFF", "900": "#000000" },
            "status": { "success": "#44CC77" }
        },
        "dark": {
            "neutral": { "0": "#FFFFFF", "900": "#121212" },
            "status": { "success": "#309053" }
        }
    },
    "semantic": {
        "textNeutral": "{palette.neutral.900}",
        "borderSuccess": "{palette.status.success}"
    },
    "semanticOverrides": {
        "dark": { "textNeutral": "{palette.neutral.0}" }
    },
    "fonts": {
        "title": { "styleName": "title" }
    },
    "borders": {
        "cardSuccess": { "color": "borderSuccess", "radius": [10, 10, 10, 10], "thickness": 2 }
    },
    "backgrounds": {
        "cardSelected": { "color": "textNeutral", "ignoringSafeArea": false }
    },
    "styles": {
        "Label": {
            "Base": { "font": "title" },
            "Primary": { "font": "title", "background": "cardSelected", "border": "cardSuccess" }
        }
    }
}
```
`semanticOverrides` may only replace names already declared in `semantic`; it
cannot introduce additional semantic colors.

Load theme into the manager:
```swift
let themeData = try Data(contentsOf: themeURL)
try await ThemesManager.setupApplicationTheme(themeData)
```

Generated style APIs expose typed `ThemeStyleID` constants and bind them to
dot-syntax style members, while `.style(...)` remains usable with a typed
identifier directly. The example APIs are checked-in Swift; this package does
not yet include an automatic generator.
```swift
extension SemanticStyle where Colors == CoreTheme.ColorSet {
    static var labelPrimary: Self { .style(CoreTheme.Styles.labelPrimary) }
}

Text("Primary")
    .style(.labelPrimary)
```
Semantic color overrides remain typed with `ColorID`:
```swift
enum CoreThemeColors {
    static let textNeutral = ColorID("textNeutral")
}

Text("Primary")
    .style(.labelPrimary.textNeutral)
```
Namespaced module registration is additive for styles: existing namespaced
style IDs are not overridden. The `SemanticStyle` / `@StyleValue` API remains
available for existing call sites.

#### Link colors
Styles can define a default semantic link color, resolved for light and dark mode:
```json
"Rich": { "font": "body", "forgroundColor": "textNeutral", "linkColor": "textLink" }
```
For typed dot syntax, the generated color set also exposes references for link overrides:
```swift
extension SemanticColorReference where Colors == CoreTheme.ColorSet {
    static var textBrand: Self { .init(CoreTheme.Colors.textBrand) }
}

Text("Read the [terms](https://example.com/terms)")
    .style(.labelRich)
Text("Read the [terms](https://example.com/terms)")
    .style(.labelRich.textNeutral.link(.textBrand))
```
The override is independent of the foreground color. Link colors use SwiftUI
`tint`, so they apply to all links in the view and can also affect controls
inside it. HTML parsing and individual link colors are not provided.

For JSON-backed modules, declare the namespace in the module theme and register
it with `JSONThemeModuleProvider`; the namespace is read from the payload rather
than duplicated in a provider type:
```json
{
  "themeId": "account-module",
  "namespace": "account"
}
```
```swift
try await ThemesManager.register(JSONThemeModuleProvider(themeData: accountThemeData))
```

![MobileTheme-Color-Font](https://user-images.githubusercontent.com/15041699/197370343-8bd27dcc-9f04-4b99-afdd-64b0030c08b9.gif)

### Architecture
- See [ARCHITECTURE.md](ARCHITECTURE.md) for model, resolution pipeline, caching, and module namespacing details.

### Development and validation

Run the macOS package tests and validate the example themes:

```sh
swift test
swift run theme-cli validate ExampleApp/ExampleApp/Resources/Theme.json
swift run theme-cli validate --base ExampleApp/ExampleApp/Resources/Theme.json \
  ExampleApp/ExampleApp/Resources/AccountTheme.json
swiftlint lint
```

Tests use Swift Testing. Suites that use the shared theme manager run under a
serialized parent suite so they cannot interfere with each other.

Color literals use `#RGB`, `#RRGGBB`, or `#AARRGGBB`; light and dark values
can be paired with `,,` (for example, `#FFFFFF,,#000000`).

SwiftLint uses the repository configuration, including `warning_threshold: 1`.
Keep its rules and threshold in place; fix findings rather than disabling rules
to pass a build.

The root Xcode workspace opens the example app and does not expose the package
test scheme. To run the package's iOS simulator tests, create an isolated package
view with links to the current source, then use an available simulator ID:

```sh
ROOT="$PWD"
PACKAGE_DIR="$(mktemp -d)"
ln -s "$ROOT/Package.swift" "$ROOT/Sources" "$ROOT/Tests" "$PACKAGE_DIR/"
(
  cd "$PACKAGE_DIR"
  xcodebuild test -scheme MobileTheme-Package \
    -destination "platform=iOS Simulator,id=SIMULATOR_ID"
)
```

Replace `SIMULATOR_ID` with an ID from `xcrun simctl list devices available`.
CI tests Xcode 27.3 and retains Xcode 26.6 compatibility coverage. The 26.6
job skips `ThemeTests/SharedThemeTests/StyleSnapshotTests` because snapshot hashes can vary by
simulator OS; the 27.3 job runs them.

### TODO (Enterprise Scale)
- Add a build-tool plugin and generated typed theme APIs per module/brand.
- Add deprecated-token validation and token governance.
- Support incremental/lazy loading of module theme payloads.
- Add optional precompiled theme artifacts for faster startup.
