import SwiftUI

/// The watch window's Timing tab.
struct WatchTimingTab: View {
    let watch: Watch

    var body: some View {
        WatchTimingPanel(watch: watch)
    }
}
