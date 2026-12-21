import Foundation

typealias ThemesManagerTests = SharedThemeTests.ThemesManagerTests

extension ThemesManagerTests {
    static func semanticThemeData() -> Data {
        let json = """
        {
            "schemaVersion": 1,
            "themeId": "unit-test",
            "palettes": {
                "light": {
                    "neutral": { "0": "#FFFFFF", "900": "#000000" },
                    "accent": { "100": "#F9DAE0" }
                },
                "dark": {
                    "neutral": { "0": "#FFFFFF", "900": "#121212" },
                    "accent": { "100": "#EC455B" }
                }
            },
            "semantic": {
                "light": {
                    "text.primary": "{palette.neutral.900}",
                    "surface.selected": "{palette.accent.100}"
                },
                "dark": {
                    "text.primary": "{palette.neutral.0}",
                    "surface.selected": "{palette.accent.100}"
                }
            },
            "fonts": {
                "title": { "styleName": "title" }
            },
            "styles": {
                "Label.Primary": {
                    "forgroundColor": "text.primary",
                    "font": "title",
                    "background": { "color": "surface.selected" }
                }
            }
        }
        """
        return Data(json.utf8)
    }
    static func semanticBorderThemeData() -> Data {
        let json = """
        {
            "schemaVersion": 1,
            "themeId": "unit-test-border",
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
                "light": {
                    "text.primary": "{palette.neutral.900}",
                    "border.success": "{palette.status.success}"
                },
                "dark": {
                    "text.primary": "{palette.neutral.0}",
                    "border.success": "{palette.status.success}"
                }
            },
            "borders": {
                "card.success": {
                    "color": "border.success",
                    "radius": [10, 0, 0, 10],
                    "thickness": 2
                }
            },
            "fonts": {
                "title": { "styleName": "title" }
            },
            "styles": {
                "Label.Primary": {
                    "forgroundColor": "text.primary",
                    "font": "title",
                    "border": "card.success"
                }
            }
        }
        """
        return Data(json.utf8)
    }

    static func semanticForegroundOverrideThemeData() -> Data {
        let json = """
        {
            "schemaVersion": 1,
            "themeId": "unit-test-foreground-override",
            "palettes": {
                "light": {
                    "neutral": { "0": "#FFFFFF" },
                    "brand": { "600": "#2673DD" }
                },
                "dark": {
                    "neutral": { "0": "#FFFFFF" },
                    "brand": { "600": "#EE2C4A" }
                }
            },
            "semantic": {
                "light": {
                    "text.brand": "{palette.brand.600}"
                },
                "dark": {
                    "text.brand": "{palette.brand.600}"
                }
            },
            "fonts": {
                "body": { "styleName": "body" }
            },
            "styles": {
                "Body": {
                    "font": "body"
                }
            }
        }
        """
        return Data(json.utf8)
    }

    static func semanticBackgroundThemeData() -> Data {
        let json = """
        {
            "schemaVersion": 1,
            "themeId": "unit-test-background",
            "palettes": {
                "light": {
                    "neutral": { "0": "#FFFFFF", "900": "#000000" },
                    "accent": { "100": "#F9DAE0" }
                },
                "dark": {
                    "neutral": { "0": "#FFFFFF", "900": "#121212" },
                    "accent": { "100": "#EC455B" }
                }
            },
            "semantic": {
                "light": {
                    "text.primary": "{palette.neutral.900}",
                    "surface.selected": "{palette.accent.100}"
                },
                "dark": {
                    "text.primary": "{palette.neutral.0}",
                    "surface.selected": "{palette.accent.100}"
                }
            },
            "backgrounds": {
                "card.selected": {
                    "color": "surface.selected",
                    "ignoringSafeArea": false
                }
            },
            "fonts": {
                "title": { "styleName": "title" }
            },
            "styles": {
                "Label.Primary": {
                    "forgroundColor": "text.primary",
                    "font": "title",
                    "background": "card.selected"
                }
            }
        }
        """
        return Data(json.utf8)
    }

    static func nestedStyleThemeData() -> Data {
        let json = """
        {
            "schemaVersion": 1,
            "themeId": "unit-test-nested-styles",
            "palettes": {
                "light": {
                    "neutral": { "0": "#FFFFFF", "900": "#000000" }
                },
                "dark": {
                    "neutral": { "0": "#FFFFFF", "900": "#121212" }
                }
            },
            "semantic": {
                "light": {
                    "text.primary": "{palette.neutral.900}"
                },
                "dark": {
                    "text.primary": "{palette.neutral.0}"
                }
            },
            "fonts": {
                "title": { "styleName": "title" }
            },
            "styles": {
                "Label": {
                    "Base": {
                        "font": "title"
                    },
                    "Primary": {
                        "forgroundColor": "text.primary",
                        "font": "title"
                    }
                }
            }
        }
        """
        return Data(json.utf8)
    }

    static func moduleReferencingBaseThemeData() -> Data {
        let json = """
        {
            "schemaVersion": 1,
            "themeId": "account-module-fallback",
            "styles": {
                "Label.Linked": {
                    "forgroundColor": "text.primary",
                    "font": "title",
                    "background": "card.selected"
                }
            }
        }
        """
        return Data(json.utf8)
    }
}
