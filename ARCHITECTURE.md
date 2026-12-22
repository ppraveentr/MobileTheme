# MobileTheme Architecture

## Goals
- Semantic-first theming API for app components.
- Typed generated style/color access for safer usage and autocomplete.
- Runtime mode support (light/dark) without style duplication.

## Theme Model
- **Palettes**: raw color scales per mode.
- **Semantic tokens**: named aliases resolved from palettes or literals.
- **Background tokens**: reusable semantic background definitions.
- **Border tokens**: reusable semantic border definitions (no light/dark
  duplication; a border resolves to a single semantic color reference).
- **Styles**: nested component style tree flattened to dot-path keys (for example, `Label.Primary`).

## Resolution Pipeline
1. Validate JSON structure, then decode it into `ThemeJSONModel`.
2. Resolve palette + semantic aliases per mode into concrete colors.
3. Build `ThemeModel` dictionaries (`colors`, `backgrounds`, `borders`, `fonts`, `styles`).
4. For light mode setup, merge dark colors into `Appearance` values.
5. Rebuild derived style/background/border maps with resolved colors, using a
   `ThemeModel.Lookup` (module-first, falling back to a base model when set).

## Style Application API
Generated style APIs expose typed `ThemeStyleID` constants and bind them to
dot-syntax `SemanticStyle` members. `View.style(_:)` still accepts a
`ThemeStyleID` or `StyleToken` directly, so typed IDs and semantic foreground
overrides share the same lookup path:
```swift
extension SemanticStyle where Colors == CoreTheme.ColorSet {
    static var labelBase: Self { .style(CoreTheme.Styles.labelBase) }
}

enum CoreThemeColors {
    static let textNeutral = ColorID("textNeutral")
}
```
Usage:
```swift
.style(.labelBase)
.style(.labelPrimary.textNeutral)
.style(.labelRich.textNeutral.link(.textBrand))
```
The optional JSON `linkColor` and typed link override resolve independently of
the foreground and are applied as a SwiftUI tint. Generated
`SemanticColorReference` members bind link overrides to the style's color set.
The example IDs are declared in checked-in Swift, allowing call sites to refer
to a named typed value instead of spelling the token string. `SemanticStyle` and
the `@StyleValue` / `@ColorValue` wrappers remain available for existing APIs.

### Common building blocks
- `StyleValue<Colors>` / `ColorValue` property wrappers support legacy
  `SemanticStyle` APIs.
- `SemanticStyle.style(_:)` / `.style(module:_:)` static builders construct a
  selection from a raw key; `StyleValue.wrappedValue` calls into these.
- Views apply style via:
  - `.style(StyleToken)`
  - `.style(StyleSelectionValue)`
  - `.style(SemanticStyle<Colors>)`
  - `.style(StyleScope, semanticColor: ColorID?)`
- Border is semantic-only at style level (`UserStyleModel.border` token); no inline `background.border`.

## Concurrency
- `ThemesManager` is a Swift `actor` (not a `@MainActor` class). Public setup
  and registration calls respect actor isolation; style and token lookup helpers
  are internal.
- `ThemeModifier` resolves styles with `.task(id:)` + `await`, keyed on the
  manager, style, foreground, and link color, so switching managers also
  re-triggers resolution.
- `.themesManager(_:)` injects an isolated manager; views default to the shared
  manager when none is injected.

## Lookup and Caching
- Base style and color lookups are dictionary-based (`O(1)`).
- `ThemesManager` includes a bounded least-recently-used cache for resolved style variants:
  - key: `themeVersion + styleID + foregroundColorID + linkColorID`
  - setup clears the cache; module registration invalidates entries that use
    the module namespace (or clears the cache for an empty namespace).

## Module Composition
- `ThemeModuleProviding` supports feature/module theme payloads (`namespace` +
  `themeData`).
- `JSONThemeModuleProvider` reads its module namespace from the theme JSON
  payload, avoiding a duplicated namespace literal in the provider.
- `ThemesManager.register(_:)` generates the module's `ThemeModel` with the
  current base model as fallback, then merges it into the app theme.
- Namespacing (`namespace.styleName`, `namespace.colorName`, etc.) prevents key
  collisions across modules; `ThemeModuleProviding.namespaced(_:)` is reused
  both for merge qualification and for wrapper-based generated keys.
- Module merge is additive for styles; a duplicate namespaced style ID throws
  `ThemeMergeError.duplicateStyle` (no silent override).
- Module themes can reference base (fallback model) colors, backgrounds,
  borders, fonts, and styles during their own resolution, via
  `ThemeModel.Lookup(primary: moduleModel, fallback: baseModel)`.

## Scalability Notes
- `ThemeValidator` statically checks a payload (unknown token refs, alias
  cycles, light/dark parity) and returns every issue at once. Modules pass
  published base tokens via `ExternalTokens` for style references; color aliases
  must resolve within their own payload, just as at runtime.
- Run `swift run theme-cli validate Theme.json` to validate a theme, or add
  `--base Theme.json` when validating a module against a base theme.
- CI validates example payloads with the CLI. There is no build-tool plugin or
  automatic typed API generator in this package yet; example typed IDs are
  checked-in Swift.
- Keep JSON semantic and tokenized to avoid duplicated style declarations.
- Future work includes generated per-module constants, plugin-based validation,
  and token governance.
