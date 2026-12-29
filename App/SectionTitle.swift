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
