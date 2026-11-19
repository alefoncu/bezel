import SwiftUI

/// Blurs money and other sensitive figures while Privacy Mode is on (View ▸ Hide Values), so the
/// window can be shown or screen-shared without exposing what the collection is worth.
struct SensitiveModifier: ViewModifier {
    @AppStorage(SettingsKey.hideValues) private var hide = false

    func body(content: Content) -> some View {
        content
            .blur(radius: hide ? 9 : 0)
            .accessibilityHidden(hide)
            .overlay {
                if hide {
                    Color.clear
                        .accessibilityElement()
                        .accessibilityLabel("Hidden")
                }
            }
            .bezelAnimation(value: hide)
    }
}

extension View {
    /// Marks a view as showing private figures.
    func sensitive() -> some View { modifier(SensitiveModifier()) }
}
