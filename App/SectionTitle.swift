import SwiftUI

struct SectionTitle: View {
    let title: LocalizedStringKey

    init(_ title: LocalizedStringKey) {
        self.title = title
    }

    var body: some View {
        Text(title)
            .textCase(nil)
            .font(.headline)
            .foregroundStyle(Color(uiColor: .label))
            .accessibilityAddTraits(.isHeader)
    }
}

extension View {
    /// Keep scrolling controls inside the safe area, above the translucent tab bar.
    @ViewBuilder func readableTabContent() -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26, *) {
            self.scrollEdgeEffectStyle(.hard, for: .bottom)
                .clipped()
                .padding(.bottom, 8)
                .toolbarBackground(.visible, for: .tabBar)
        } else {
            legacyTabContent
        }
        #else
        legacyTabContent
        #endif
    }

    private var legacyTabContent: some View {
        self.clipped()
            .padding(.bottom, 8)
            .toolbarBackground(.visible, for: .tabBar)
    }
}
