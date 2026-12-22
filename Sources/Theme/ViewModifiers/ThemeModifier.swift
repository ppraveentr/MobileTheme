//
//  ThemeModifier.swift
//  Theme
//
//  Created by Praveen Prabhakar on 11/09/22.
//

import SwiftUI
import ThemeCore

/// A modifier that applies a resolved theme style from the consolidated theme registry.
public struct ThemeModifier: ViewModifier {
    let styleID: ThemeStyleID
    let foregroundColorID: ColorID?
    let linkColorID: ColorID?
    let viewState: ViewState

    @Environment(\.themesManager) private var manager
    @State private var themeStyle: ThemeModel.UserStyle?

    /// Refreshes the resolved style when the manager or token selection changes.
    public func body(content: Content) -> some View {
        let resolvedStyleID = styleID.appendingState(viewState)
        let taskID = ResolvedStyleTaskID(
            managerID: ObjectIdentifier(manager),
            styleID: resolvedStyleID,
            foregroundColorID: foregroundColorID,
            linkColorID: linkColorID
        )
        let backGroundStyle = themeStyle?.background
        return content
            .task(id: taskID) {
                for await _ in await manager.themeUpdates() {
                    let style = await manager.resolvedStyle(
                        styleID: resolvedStyleID,
                        foregroundColorID: foregroundColorID,
                        linkColorID: linkColorID
                    )
                    if !Task.isCancelled {
                        themeStyle = style
                    }
                }
            }
            .theme(themeStyle?.font)
            .theme(.foreground(color: themeStyle?.forground))
            .modifier(LinkTintModifier(color: themeStyle?.linkColor))
            .theme(.background(color: backGroundStyle?.color, ignoreSafeArea: backGroundStyle?.ignoringSafeArea))
            .gradientStyle(backGroundStyle?.gradient, ignoreSafeArea: backGroundStyle?.ignoringSafeArea ?? false)
            .theme(themeStyle?.border)
            .theme(themeStyle?.alignment)
    }
}

private struct ResolvedStyleTaskID: Hashable {
    let managerID: ObjectIdentifier
    let styleID: ThemeStyleID
    let foregroundColorID: ColorID?
    let linkColorID: ColorID?
}

public extension View {
    /// Applies a generated, typed theme style identifier.
    /// - Parameters:
    ///   - styleID: Generated style identifier.
    ///   - viewState: Optional component state suffix.
    /// - Returns: Modified ``View`` that incorporates the theme modifier.
    func style(_ styleID: ThemeStyleID, viewState: ViewState = .normal) -> some View {
        style(StyleToken(styleID: styleID), viewState: viewState)
    }

    /// Applies a generated semantic style token.
    /// - Parameters:
    ///   - semanticStyleToken: Generated semantic style token.
    ///   - viewState: Optional component state suffix.
    /// - Returns: Modified ``View`` that incorporates the theme modifier.
    func style(_ semanticStyleToken: StyleToken, viewState: ViewState = .normal) -> some View {
        modifier(
            ThemeModifier(
                styleID: semanticStyleToken.styleID,
                foregroundColorID: semanticStyleToken.foregroundColorID,
                linkColorID: semanticStyleToken.linkColorID,
                viewState: viewState
            )
        )
    }

    /// Applies a generated semantic style selection.
    /// - Parameters:
    ///   - selection: Style selection with optional semantic foreground color.
    ///   - viewState: Optional component state suffix.
    /// - Returns: Modified ``View`` that incorporates the theme modifier.
    func style(_ selection: StyleSelectionValue, viewState: ViewState = .normal) -> some View {
        style(
            StyleToken(
                styleID: selection.semanticStyle.styleID,
                foregroundColorID: selection.semanticColor,
                linkColorID: selection.linkColor
            ),
            viewState: viewState
        )
    }

    /// Applies a generated semantic style selection bound to a semantic color set.
    /// - Parameters:
    ///   - selection: Style selection that can chain semantic color members.
    ///   - viewState: Optional component state suffix.
    /// - Returns: Modified ``View`` that incorporates the theme modifier.
    func style<Colors>(
        _ selection: SemanticStyle<Colors>,
        viewState: ViewState = .normal
    ) -> some View where Colors: SemanticColor {
        style(selection.selection, viewState: viewState)
    }

    /// Applies a generated semantic style scope with optional semantic foreground override.
    /// - Parameters:
    ///   - semanticStyle: Generated semantic style scope.
    ///   - semanticColor: Optional semantic foreground color override.
    ///   - viewState: Optional component state suffix.
    /// - Returns: Modified ``View`` that incorporates the theme modifier.
    func style(_ semanticStyle: StyleScope, semanticColor: ColorID? = nil, viewState: ViewState = .normal) -> some View {
        let styleToken = semanticColor.map { semanticStyle.foreground($0) } ?? semanticStyle.style
        return style(styleToken, viewState: viewState)
    }
}
