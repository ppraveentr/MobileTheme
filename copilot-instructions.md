# Copilot Instructions: JSON-Driven SwiftUI Theme and Component Styling

## Purpose

Apply these instructions when adding or changing SwiftUI design-system code in this project.

The app uses a JSON-driven styling system. Existing color palettes and font-style definitions are **primitive tokens**. SwiftUI components must use resolved, semantic, typed styles—not raw palette values, JSON paths, or ad hoc view modifiers.

The design system must support:

- Existing visual parity with legacy components
- Multiple brands or palettes
- Light and dark mode
- Optional increased-contrast variants
- Runtime JSON loading with bundled fallback
- Reusable, strongly typed SwiftUI components
- Incremental migration of existing screens

Light/dark resolution, schema and token validation, the `theme-cli` validator,
actor-isolated managers, bounded caching, and manager environment injection are
implemented. Increased contrast, remote/disk loading, an observable store,
component-state contracts, a build-tool plugin, and typed API generation are
design goals, not existing APIs. The examples below that discuss those goals are
proposals; do not assume they are already available.

---

## Non-negotiable architecture

Use the implemented pipeline:

```text
Module Theme.json names tokens
→ optional theme-cli validation in development and CI
→ schema validation and Decodable payload
→ alias resolution into concrete theme styles
→ ThemesManager actor and namespaced module registration
→ SwiftUI environment and style modifier
→ components render typed styles
```

### Rules

1. Do not let SwiftUI views or components decode JSON.
2. Do not let components access JSON dictionaries, token-path strings, palette keys, or raw style-name strings.
3. Do not hardcode `Color`, `Font`, spacing, radius, border, or shadow values in feature views or reusable components.
4. Do not make one large generic component with many Boolean style flags.
5. Do not make components choose `light` or `dark` palettes themselves.
6. Do not derive dark colors by blindly inverting light colors.
7. Resolve all aliases and mode-specific values before styles reach the SwiftUI view hierarchy.
8. Use generated `ThemeStyleID` values for component and screen style references.
9. Register module themes with the core theme manager before rendering that module.
10. Keep the last validated theme active if a remote payload is invalid.

---

## Module theme architecture

Each feature module may own a theme payload. Validate it with `theme-cli`,
using `--base` when it references base tokens. Typed IDs in the example app
are checked-in Swift; the package does not yet include a code generator or
build-tool plugin. The core theme package handles runtime validation,
resolution, registration, and base-theme fallback for module references.

```text
FeatureModule/Theme.json
→ theme-cli validate --base BaseTheme.json FeatureModule/Theme.json
→ checked-in typed style IDs + module theme provider
→ ThemesManager.register(featureThemeProvider)
→ consolidated style lookup by ThemeStyleID
```

Prefer typed style IDs in SwiftUI code:

```swift
public enum AccountThemeStyles {
    public static let labelPrimary = ThemeStyleID("account.Label.Primary")
    public static let labelBrand = ThemeStyleID("account.Label.Brand")
}
```

Module providers must register into the core manager before their views render:

```swift
public struct AccountThemeProvider: ThemeModuleProviding {
    public static let namespace = "account"
    public let themeData: Data
}

try await ThemesManager.register(AccountThemeProvider(themeData: themeData))
```

The manager namespaces module-local style keys as `namespace.styleName` when it consolidates module styles. Typed IDs must use that same namespaced value. Use the shared manager by default; isolated managers injected with `.themesManager(_:)` are supported for cases such as separate brands, windows, previews, and tests.

---

## Token layers

Use three layers. Never bypass a layer.

### 1. Primitive tokens

Primitive tokens are raw design values. They are not used directly by SwiftUI components.

Examples:

```text
palette.neutral.0
palette.neutral.950
palette.brand.400
palette.brand.600
font.inter.regular
font.inter.semibold
space.8
space.16
radius.12
```

### 2. Semantic tokens

Semantic tokens describe purpose, not a literal color or font value. They are mode-aware.

Examples:

```text
surface.canvas
surface.raised
surface.selected
text.primary
text.secondary
text.inverse
border.subtle
border.focus
icon.primary
action.primary.background
action.primary.foreground
status.error.foreground
typography.body
typography.button.label
```

### 3. Component tokens (design goal)

Component tokens describe a specific component part, variant, and state. They normally reference semantic tokens.

Examples:

```text
button.primary.container.default
button.primary.container.pressed
button.primary.label.default
button.primary.label.disabled
textField.default.border.focused
textField.default.border.error
card.summary.surface
card.summary.title
```

---

## JSON conventions

### Theme structure

Use one stable semantic contract. Shared semantic mappings reference the active mode's palette; `semanticOverrides` supplies only role mappings that intentionally differ by mode. Every override must target a name declared in `semantic`; overrides cannot introduce new semantic colors. Components retain the same logical style keys.

```json
{
  "schemaVersion": 1,
  "themeId": "default",
  "palettes": {
    "light": {
      "neutral": {
        "0": "#FFFFFF",
        "50": "#F7F7F8",
        "600": "#5F6368",
        "900": "#1C1B1F"
      },
      "brand": {
        "400": "#4A86FF",
        "600": "#0057D9"
      }
    },
    "dark": {
      "neutral": {
        "0": "#FFFFFF",
        "50": "#F4F4F5",
        "300": "#C7C7CC",
        "900": "#1B1B1F",
        "950": "#101114"
      },
      "brand": {
        "400": "#78A5FF",
        "600": "#3D7CF2"
      }
    }
  },
  "semantic": {
    "surface.canvas": "{palette.neutral.0}",
    "surface.raised": "{palette.neutral.50}",
    "text.primary": "{palette.neutral.900}",
    "text.secondary": "{palette.neutral.600}",
    "action.primary.background": "{palette.brand.600}",
    "action.primary.foreground": "{palette.neutral.0}"
  },
  "semanticOverrides": {
    "dark": {
      "surface.canvas": "{palette.neutral.950}",
      "text.primary": "{palette.neutral.50}",
      "text.secondary": "{palette.neutral.300}"
    }
  },
  "fonts": {
    "body": { "styleName": "body" }
  },
  "styles": {
    "Label": {
      "Primary": { "font": "body", "forgroundColor": "text.primary" }
    }
  }
}
```

### JSON rules

- Use semantic aliases such as `"{text.primary}"`, not duplicated raw hex values in component definitions.
- Every remote payload must include `schemaVersion`, `themeId`, and an optional payload version or ETag.
- `components` and component-state contracts are not supported by the current
  schema; express current component styles in `styles`.
- For future component contracts, validate unknown variants and missing values.
- Optional values may use documented fallback rules.
- Do not allow arbitrary screen-level keys to create unreviewed visual styles.

---

## Dark mode and contrast

### Theme mode selection (proposed preference and contrast support)

Support these preferences:

```swift
enum ThemePreference: String, Codable, Sendable {
    case system
    case light
    case dark
}

enum ThemeMode: String, Codable, Sendable {
    case light
    case dark
}
```

When preference and contrast support are implemented, resolve the active mode
in this order:

1. User preference of `.light` or `.dark` wins.
2. A `.system` preference uses SwiftUI `colorScheme`.
3. Select the theme's palette, then apply shared semantic mappings and the resulting mode's semantic overrides.
4. Apply an increased-contrast override last, when supplied.
5. Resolve component tokens after semantic tokens have been resolved.

### Requirements

- A theme must provide intentional light and dark values for all required semantic color roles through its palette and any necessary semantic overrides.
- Do not automatically invert colors to generate dark mode.
- Typography should normally be mode-independent.
- Typography may vary by accessibility requirement only when explicitly designed and documented.
- Preserve Dynamic Type. Map typography tokens to a text style and scaling behavior; do not use fixed font sizes without `relativeTo:`.
- Test color contrast for default, disabled, selected, focused, error, and pressed states in both modes.

---

## Swift types and protocol contracts

The following protocol examples are proposed component contracts, not current
package APIs.

Protocols define semantic capability. Payload structs mirror JSON. Resolved structs conform to protocols.

### Do this

```swift
protocol ThemeProviding {
    var colors: any ColorTokensProviding { get }
    var typography: any TypographyTokensProviding { get }
    var buttons: any ButtonStyleRegistryProviding { get }
    var textFields: any TextFieldStyleRegistryProviding { get }
}

protocol ColorTokensProviding {
    var canvas: Color { get }
    var raisedSurface: Color { get }
    var textPrimary: Color { get }
    var textSecondary: Color { get }
    var borderSubtle: Color { get }
}

protocol ButtonStyleProviding {
    var container: any ControlStateColorProviding { get }
    var label: any ControlStateColorProviding { get }
    var minimumHeight: CGFloat { get }
    var horizontalPadding: CGFloat { get }
    var cornerRadius: CGFloat { get }
    var font: Font { get }
}

protocol ControlStateColorProviding {
    var normal: Color { get }
    var pressed: Color { get }
    var disabled: Color { get }
}

enum ButtonVariant: String, Codable, Hashable, Sendable {
    case primary
    case secondary
    case destructive
}
```

### Do not do this

```swift
// Do not expose raw JSON dictionaries to SwiftUI components.
let color = payload["button.primary.container.default"]

// Do not require string paths in component APIs.
AppButton(styleKey: "button.primary")

// Do not encode every visual property as an unrelated Boolean.
AppButton(isPrimary: true, isRounded: true, isLarge: true)
```

### Resolved concrete types

```swift
struct ResolvedButtonStyle: ButtonStyleProviding {
    let container: any ControlStateColorProviding
    let label: any ControlStateColorProviding
    let minimumHeight: CGFloat
    let horizontalPadding: CGFloat
    let cornerRadius: CGFloat
    let font: Font
}

struct ResolvedTheme: ThemeProviding {
    let colors: any ColorTokensProviding
    let typography: any TypographyTokensProviding
    let buttons: any ButtonStyleRegistryProviding
    let textFields: any TextFieldStyleRegistryProviding
}
```

Do not make payload structs conform to UI-facing style protocols unless they are already fully validated and resolved.

---

## Resolver requirements

The package already has a `ThemeResolver` for light/dark theme resolution. The
following protocol and contrast/component requirements describe future work.

```swift
protocol ThemeResolving {
    func resolve(
        payload: ThemePayload,
        mode: ThemeMode,
        contrast: AccessibilityContrast
    ) throws -> ResolvedTheme
}
```

The resolver must:

1. Verify the supported `schemaVersion`.
2. Select the active light or dark branch.
3. Resolve alias references recursively.
4. Detect alias cycles.
5. Convert raw values to platform values such as `Color`, `Font`, and `CGFloat`.
6. Validate mandatory semantic tokens.
7. Validate mandatory component tokens for every supported variant.
8. Use only documented fallbacks.
9. Return an immutable resolved theme.
10. Never expose unresolved aliases to the UI layer.

Use a diagnostics result for development builds that identifies missing paths, invalid hex values, unsupported variants, and fallback use.

---

## Loader and cache requirements

The current implementation has a bounded in-memory resolved-style cache, but no
disk/remote repository or last-known-good payload loader. The following
repository and cache requirements are future design goals. Do not place
loading or cache logic in a SwiftUI view.

```text
ThemeStore
→ ThemeRepository
→ memory cache
→ disk cache
→ bundle source / remote source
→ JSON decoder
→ resolver
```

### Startup behavior

1. Use the in-memory resolved theme when present.
2. Otherwise load the last validated disk payload.
3. Otherwise load a bundled default JSON theme.
4. Render immediately using that validated result.
5. Refresh the remote payload in the background.
6. Replace the current theme only after the new payload validates and resolves successfully.
7. Keep the active last-known-good theme if fetch, parsing, or resolution fails.

### Cache keys

Use a cache key that includes:

```text
themeId + schemaVersion + platform + appMajorVersion
```

When tenant or brand customization exists, include the tenant/brand identifier as well.

### Invalidate cache when

- The JSON schema becomes incompatible
- The active brand or tenant changes
- The payload expires according to TTL or server cache metadata
- The user logs out and themes are tenant-specific
- A feature-flag context that affects tokens changes
- The app deliberately resets styling during development/testing

Cache raw validated JSON payloads. Optionally cache a serialized resolved representation only if it is stable and safe to recreate across app versions. Always revalidate after app upgrades when schema rules may have changed.

---

## Observable environment delivery

The current `.themesManager(_:)` modifier injects a `ThemesManager` actor.
The observable store below is a proposed delivery mechanism, not an existing API
or the JSON source of truth.

```swift
@Observable
@MainActor
final class ThemeStore {
    private(set) var theme: ResolvedTheme
    private(set) var activeMode: ThemeMode
    private(set) var state: ThemeLoadState = .ready

    private let repository: ThemeLoading
    private let resolver: ThemeResolving

    init(
        theme: ResolvedTheme,
        activeMode: ThemeMode,
        repository: ThemeLoading,
        resolver: ThemeResolving
    ) {
        self.theme = theme
        self.activeMode = activeMode
        self.repository = repository
        self.resolver = resolver
    }

    func load(mode: ThemeMode) async {
        state = .loading
        do {
            let payload = try await repository.loadPayload()
            theme = try resolver.resolve(
                payload: payload,
                mode: mode,
                contrast: .standard
            )
            activeMode = mode
            state = .ready
        } catch {
            state = .usingFallback(error)
        }
    }
}
```

Inject one store at the app composition root:

```swift
RootView()
    .environment(themeStore)
```

Components use the resolved theme:

```swift
struct AppButton: View {
    @Environment(ThemeStore.self) private var themeStore

    let title: String
    let variant: ButtonVariant
    let action: () -> Void
    let isEnabled: Bool

    var body: some View {
        let style = themeStore.theme.buttons[variant]
        let background = isEnabled ? style.container.normal : style.container.disabled
        let foreground = isEnabled ? style.label.normal : style.label.disabled

        Button(action: action) {
            Text(title)
                .font(style.font)
                .foregroundStyle(foreground)
                .frame(minHeight: style.minimumHeight)
                .padding(.horizontal, style.horizontalPadding)
                .frame(maxWidth: .infinity)
                .background(background)
                .clipShape(
                    RoundedRectangle(
                        cornerRadius: style.cornerRadius,
                        style: .continuous
                    )
                )
        }
        .disabled(!isEnabled)
    }
}
```

Do not inject raw payloads or generic `[String: Any]` token maps into SwiftUI environment.

---

## Component authoring rules

When creating a component:

1. Identify its semantic and component style contract before writing the view.
2. Use controlled enums for variants and states.
3. Read resolved style protocols from the active theme.
4. Keep interaction state native to SwiftUI, for example `isPressed`, `isEnabled`, focus, and accessibility state.
5. Use the resolved component style to determine how that state looks.
6. Provide preview fixtures for light, dark, and fallback themes.
7. Test the component against the legacy counterpart before migration.

### Example component contract

```swift
enum TextFieldVariant: String, Codable, Hashable, Sendable {
    case standard
    case inline
    case search
}

enum FieldState: Hashable, Sendable {
    case normal
    case focused
    case error
    case disabled
}
```

Use `TextFieldVariant` and `FieldState`; do not use raw token strings such as `"textField.inline.border.error"` in the component API.

---

## Migration rules for the existing app

- Audit each legacy component before replacing it.
- Create a parity matrix with visual properties, states, accessibility behavior, and edge cases.
- Extract observed legacy colors, typography, spacing, radii, borders, and elevation into primitive and semantic tokens.
- Create a SwiftUI component only after required parity states are represented in JSON and the resolver.
- Migrate one screen or feature at a time.
- Keep a migration adapter only when it prevents duplicate styling during transition; delete it after migration is complete.
- Do not modify a legacy component solely to imitate the new SwiftUI API.

### Required parity states

Validate, when applicable:

- Default
- Pressed
- Disabled
- Selected
- Focused
- Error
- Loading
- Empty
- Light mode
- Dark mode
- Increased contrast
- Dynamic Type sizes
- VoiceOver labels and traits

---

## Testing requirements

Run `swift test`, `swiftlint lint`, and the CLI and iOS simulator checks
documented in `README.md`. Preserve `warning_threshold: 1` and existing
SwiftLint rules; fix findings instead of disabling rules to pass a build.
Use Swift Testing for package tests. Keep tests that mutate `ThemesManager.shared`
under the serialized `SharedThemeTests` suite to avoid cross-suite interference.
The contrast, remote-loading, and component-state tests below apply when those
capabilities are implemented.

### Unit tests

Test:

- JSON decoding
- Schema-version compatibility
- Alias resolution
- Alias-cycle detection
- Light and dark token resolution
- Contrast override resolution
- Missing required token failures
- Fallback behavior
- Cache read/write/invalidation
- Theme replacement only after successful validation

### Snapshot or UI tests

Test each supported component variant and state in:

- Light mode
- Dark mode
- Increased contrast when available
- Dynamic Type accessibility sizes
- Enabled and disabled states
- Error and focus states when applicable

### Development diagnostics

In debug builds, log or surface:

- Theme ID and payload version
- Active mode
- Fallback theme usage
- Missing or unused component style keys
- Invalid token references
- Any component variant that resolves through a fallback

---

## Copilot implementation checklist

Before suggesting code, verify:

- [ ] Is the data source JSON payload, not hardcoded styles?
- [ ] Are payload structs separate from resolved runtime types?
- [ ] Is the relevant protocol semantic rather than a mirror of JSON?
- [ ] Are token aliases resolved before rendering?
- [ ] Does the theme support both light and dark mappings?
- [ ] Are component APIs enum-based and free of token strings?
- [ ] Is a last-known-good/bundled fallback retained?
- [ ] Is caching outside SwiftUI views?
- [ ] Does the change preserve Dynamic Type and accessibility?
- [ ] Is there a test or preview for both modes?

---

## Rule of thumb

**JSON names tokens. The resolver builds types. Protocols define usage. The environment publishes resolved styles. Components render semantic contracts.**
