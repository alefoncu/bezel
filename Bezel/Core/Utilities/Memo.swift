import SwiftData
import SwiftUI

/// Remembers the last result of an expensive computation and reuses it while the key is unchanged.
/// It is a plain reference type held in `@State`, so reading it during `body` never triggers a redraw.
@MainActor
final class Memo<Key: Equatable, Value> {
    private var key: Key?
    private var value: Value?

    func get(_ newKey: Key, _ make: () -> Value) -> Value {
        if let key, key == newKey, let value { return value }
        let made = make()
        key = newKey
        value = made
        return made
    }
}

private struct TracksSavedData: ViewModifier {
    @Binding var revision: Int

    func body(content: Content) -> some View {
        content.onReceive(NotificationCenter.default.publisher(for: ModelContext.didSave)) { _ in revision &+= 1 }
    }
}

extension View {
    /// Bumps `revision` after every SwiftData save. Screens that derive heavy aggregates from the whole
    /// collection key their `Memo` on it, so a redraw that didn't change the data costs nothing.
    func tracksSavedData(_ revision: Binding<Int>) -> some View {
        modifier(TracksSavedData(revision: revision))
    }
}
