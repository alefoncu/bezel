import SwiftUI

/// The serif heading at the top of a screen, with optional controls beside it.
struct ScreenHeader<Trailing: View>: View {
    let title: String
    var eyebrow: String?
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(alignment: .lastTextBaseline, spacing: Spacing.l) {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                if let eyebrow { Eyebrow(eyebrow) }
                Text(title)
                    .font(.display(30))
                    .lineLimit(1)
                    .accessibilityAddTraits(.isHeader)
            }
            Spacer(minLength: 0)
            trailing
        }
    }
}

extension ScreenHeader where Trailing == EmptyView {
    init(title: String, eyebrow: String? = nil) {
        self.init(title: title, eyebrow: eyebrow) { EmptyView() }
    }
}
