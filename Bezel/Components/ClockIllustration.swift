import SwiftUI

/// A small line-drawn watch whose hands show the real time. Used for empty states.
struct ClockIllustration: View {
    var size: CGFloat = 96

    var body: some View {
        MotionReader { allowed in
            TimelineView(.periodic(from: .now, by: allowed ? 1 : 60)) { context in
                let parts = Calendar.current.dateComponents([.hour, .minute, .second], from: context.date)
                let second = Double(parts.second ?? 0)
                let minute = Double(parts.minute ?? 0) + second / 60
                let hour = Double((parts.hour ?? 0) % 12) + minute / 60
                ZStack {
                    Circle().strokeBorder(.secondary.opacity(0.5), lineWidth: size * 0.04)
                    Circle().strokeBorder(.secondary.opacity(0.25), lineWidth: 1).padding(size * 0.12)
                    ForEach(0..<12, id: \.self) { tick in
                        Capsule()
                            .fill(.secondary.opacity(tick % 3 == 0 ? 0.8 : 0.4))
                            .frame(width: size * 0.018, height: size * (tick % 3 == 0 ? 0.09 : 0.05))
                            .offset(y: -size * 0.38)
                            .rotationEffect(.degrees(Double(tick) * 30))
                    }
                    hand(length: 0.24, width: 0.035, angle: hour * 30, color: .primary)
                    hand(length: 0.34, width: 0.025, angle: minute * 6, color: .primary)
                    hand(length: 0.36, width: 0.012, angle: second * 6, color: .accentColor)
                        .animation(allowed ? .smooth(duration: 0.25) : nil, value: second)
                    Circle().fill(Color.accentColor).frame(width: size * 0.07)
                }
                .frame(width: size, height: size)
            }
        }
        .accessibilityHidden(true)
    }

    private func hand(length: Double, width: Double, angle: Double, color: Color) -> some View {
        Capsule()
            .fill(color)
            .frame(width: size * width, height: size * length)
            .offset(y: -size * length / 2)
            .rotationEffect(.degrees(angle))
    }
}
