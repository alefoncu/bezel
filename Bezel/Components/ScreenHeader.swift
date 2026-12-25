import SwiftUI

/// The serif heading at the top of a screen, with a summary line or controls beside it.
struct ScreenHeader<Trailing: View>: View {
    let title: String
    var eyebrow: String?
    /// Set when the summary line shows money: it blurs with "hide values", the title does not.
    var eyebrowIsSensitive = false
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(alignment: .lastTextBaseline, spacing: Spacing.l) {
            Text(title)
                .font(.display(30))
                .lineLimit(1)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            if let eyebrow {
                Text(eyebrow).font(.system(size: 13)).foregroundStyle(Theme.ink2).lineLimit(1)
                    .modifier(ConditionalSensitive(isOn: eyebrowIsSensitive))
            }
            trailing
        }
    }
}

extension ScreenHeader where Trailing == EmptyView {
    init(title: String, eyebrow: String? = nil, eyebrowIsSensitive: Bool = false) {
        self.init(title: title, eyebrow: eyebrow, eyebrowIsSensitive: eyebrowIsSensitive) { EmptyView() }
    }
}
