import SwiftUI

extension WatchImageView {
    /// The usual way to show a given watch: its photo, or a dial drawn in its own colours.
    init(watch: Watch, maxPixelSize: Int, showsCatalogCredit: Bool = false) {
        self.init(fileName: watch.primaryImageFileName, maxPixelSize: maxPixelSize, identity: watch.marketIdentity,
                  showsCatalogCredit: showsCatalogCredit, dialDescription: watch.dialDescription,
                  caseMaterial: watch.caseMaterial)
    }
}

/// A small staged picture for rows.
struct WatchThumbnail: View {
    let watch: Watch
    var size: CGFloat = 48

    var body: some View {
        WatchImageView(watch: watch, maxPixelSize: Int(size * 3))
            .frame(width: size, height: size)
            .clipShape(.rect(cornerRadius: size * 0.22, style: .continuous))
    }
}

/// The same row everywhere something needs doing: picture, watch, reason, action.
struct WatchTaskRow<Actions: View>: View {
    let watch: Watch
    let reason: String
    var reasonColor: Color = .secondary
    let open: () -> Void
    @ViewBuilder var actions: Actions

    var body: some View {
        // Side by side when there is room; in a narrow window the buttons drop under the text.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Spacing.m) {
                label.frame(minWidth: 250)
                actions.fixedSize()
            }
            VStack(alignment: .leading, spacing: Spacing.s) {
                label
                actions.fixedSize().padding(.leading, 48 + Spacing.m)
            }
        }
        .padding(.vertical, Spacing.m - 2)
    }

    private var label: some View {
        Button(action: open) {
            HStack(spacing: Spacing.m) {
                WatchThumbnail(watch: watch)
                VStack(alignment: .leading, spacing: 3) {
                    Text(watch.displayName).font(.system(size: 13.5, weight: .semibold)).lineLimit(1)
                    Text(reason).font(.system(size: 12.5)).foregroundStyle(reasonColor).lineLimit(2)
                }
                Spacer(minLength: 0)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }
}
