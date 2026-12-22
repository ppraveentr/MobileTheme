//
//  ExModuleView.swift
//  ExampleApp
//
//  Created by Praveen Prabhakar on 17/09/22.
//

import SwiftUI
import Theme

/// Module namespaces: styles registered from a separate theme JSON.
struct ExModuleView: View {
    var body: some View {
        ExampleSection("Namespace: account") {
            Text("account.Label.Base")
                .style(.accountLabelBase)
            Text("account.Label.Primary")
                .padding()
                .style(.accountLabelPrimary.textNeutral)
            Text("account.Label.Brand")
                .style(.accountLabelBrand.textBrand)
        }
    }
}

// MARK: Preview

#Preview {
    ScrollView { VStack { ExModuleView() }.padding() }
        .task {
            await ThemeLoader.setupApplicationTheme()
        }
}
