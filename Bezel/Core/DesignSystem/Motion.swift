import SwiftUI

/// Animation that respects both the system "Reduce Motion" setting and Bezel's own switch in Settings.
struct BezelAnimationModifier<Value: Equatable>: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var systemReduce
    @AppStorage(SettingsKey.reduceAnimations) private var appReduce = false
    let animation: Animation
    let value: Value

    func body(content: Content) -> some View {
        content.animation(systemReduce || appReduce ? nil : animation, value: value)
    }
}

/// Reads whether motion is allowed, for views that drive their own animation (TimelineView, transitions).
struct MotionReader<Content: View>: View {
    @Environment(\.accessibilityReduceMotion) private var systemReduce
    @AppStorage(SettingsKey.reduceAnimations) private var appReduce = false
    @ViewBuilder let content: (_ allowed: Bool) -> Content

    var body: some View { content(!(systemReduce || appReduce || AppRuntime.isRunningTests)) }
}

extension View {
    func bezelAnimation<Value: Equatable>(_ animation: Animation = .smooth, value: Value) -> some View {
        modifier(BezelAnimationModifier(animation: animation, value: value))
    }
}
