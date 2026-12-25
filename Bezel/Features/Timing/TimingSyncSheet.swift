import SwiftData
import SwiftUI

/// Takes one measurement: wait for the second hand to reach 12, press SYNC, add optional details, save.
/// Starts a session if the watch has none in progress; otherwise adds to the active one. Nothing is
/// stored until the measurement is saved, so cancelling never leaves an empty session behind.
struct TimingSyncSheet: View {
    let watch: Watch
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @AppStorage(SettingsKey.defaultTimingPosition) private var defaultPosition: TimingPosition = .onWrist

    private enum Step: Equatable {
        case ready
        case captured(Date)
        case saved(rate: Double?, confidence: TimingConfidence)
    }

    @State private var step: Step = .ready
    @State private var position: TimingPosition = .unknown
    @State private var wearState: WearState = .unknown
    @State private var note = ""
    @State private var errorMessage: String?

    private var activeSession: TimingSession? { watch.allTimingSessions.first { $0.status == .active } }
    private var priorCount: Int { activeSession?.allMeasurements.count ?? 0 }
    private var isFirstMeasurement: Bool { priorCount == 0 }
    private var title: String {
        if case .saved = step { return loc("Measurement Saved") }
        return activeSession == nil ? loc("New Timing Session") : loc("Add Measurement")
    }

    /// The one place with a full blue ground: the instrument.
    private static let instrument = Theme.color(0x0E1B45)

    var body: some View {
        VStack(spacing: Spacing.s) {
            VStack(spacing: 2) {
                Text(title).font(.display(22)).accessibilityAddTraits(.isHeader)
                Text(watch.displayName).font(.system(size: 13)).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            switch step {
            case .ready: ready
            case .captured(let reference): captured(reference)
            case .saved(let rate, let confidence): saved(rate: rate, confidence: confidence)
            }
            Spacer(minLength: 0)
            if case .saved = step {} else {
                Button("Cancel") { dismiss() }
                    .buttonStyle(.borderless)
                    .keyboardShortcut(.cancelAction)
            }
        }
        .padding(.horizontal, Theme.margin)
        .padding(.vertical, Spacing.l)
        .frame(minWidth: 480, idealWidth: 520, maxWidth: .infinity, minHeight: 500, maxHeight: .infinity)
        .background(Self.instrument)
        .environment(\.colorScheme, .dark)
        .presentationBackground(Self.instrument)
        .alert("Couldn't Save", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
        .onAppear { position = isFirstMeasurement ? .unknown : defaultPosition }
    }

    // MARK: Steps

    private var ready: some View {
        // Sized to fit the smallest app window.
        VStack(spacing: Spacing.m) {
            VStack(spacing: Spacing.s) {
                Text("Wait until the second hand of your watch reaches 12.")
                    .font(.title3.weight(.medium))
                    .multilineTextAlignment(.center)
                Text(isFirstMeasurement
                     ? loc("Press SYNC at that instant. This first measurement is your starting point.")
                     : loc("Press SYNC at that instant, as you did last time."))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            // Reference time inside a bare ring: no hands, so the only second hand in view is the watch's.
            ZStack {
                DialRing()
                TimelineView(.periodic(from: .now, by: 0.05)) { timeline in
                    Text(timeline.date.formatted(.dateTime.hour().minute().second().secondFraction(.fractional(2))))
                        .font(.system(size: 20, weight: .light, design: .monospaced))
                        .monospacedDigit()
                        .accessibilityLabel("Reference time")
                        .accessibilityAddTraits(.updatesFrequently)
                }
            }
            .frame(width: 170, height: 170)

            Button {
                capture()
            } label: {
                Text("SYNC")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(Self.instrument)
                    .frame(width: 240, height: 56)
                    .background(.white, in: .capsule)
                    .contentShape(.capsule)
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.defaultAction)
            .accessibilityHint("Press when the second hand reaches 12. Return also works.")

            VStack(spacing: Spacing.s) {
                Text("The rate is how many seconds your watch gains or loses each day. Don't set the watch between readings: leave the crown alone until the next one.")
                    .font(.system(size: 13))
                Text(isFirstMeasurement
                     ? loc("For the first reading it only needs to be roughly right, within 30 seconds. Take the next one hours or days later.")
                     : loc("Human timing is accurate to about a quarter of a second. This isn't a substitute for a watchmaker's equipment."))
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: 400)
        }
    }

    private func captured(_ reference: Date) -> some View {
        let offset = TimingEngine.offset(atReference: reference)
        return VStack(spacing: Spacing.l) {
            VStack(spacing: Spacing.xs) {
                Text("Captured at \(reference.formatted(.dateTime.hour().minute().second().secondFraction(.fractional(3))))")
                    .font(.headline.monospacedDigit())
                Text(offsetDescription(offset))
                    .foregroundStyle(.secondary)
            }

            Form {
                if !isFirstMeasurement {
                    Picker("Position since last measurement", selection: $position) {
                        ForEach(TimingPosition.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                }
                Picker("Wear", selection: $wearState) {
                    ForEach(WearState.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                TextField("Note", text: $note, prompt: Text("Optional"))
            }
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)
            .scrollDisabled(true)
            .frame(height: isFirstMeasurement ? 130 : 175)

            HStack {
                Button("Retake") { step = .ready }
                Spacer()
                Button("Save Measurement") { save(reference: reference, offset: offset) }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
            }
        }
    }

    private func saved(rate: Double?, confidence: TimingConfidence) -> some View {
        VStack(spacing: Spacing.l) {
            Image(systemName: "checkmark.circle")
                .font(.system(size: 44, weight: .light))
                .accessibilityHidden(true)
            Text("Measurement saved.").font(.title3.weight(.medium))
            if let rate {
                Text(TimingRateFormatter.string(secondsPerDay: rate)).font(.figure(56))
                Text("Session so far: \(TimingRateFormatter.string(secondsPerDay: rate)) (\(confidence.title.lowercased()) confidence)")
                    .font(.callout.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Text("Come back in a few hours, ideally tomorrow, and take another reading without setting the watch.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Button("Done") { dismiss() }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
        }
    }

    // MARK: Actions

    private func capture() {
        step = .captured(Date.now) // Capture at the instant either input fires.
        Haptics.tap()
    }

    private func offsetDescription(_ offset: Double) -> String {
        let magnitude = abs(offset).formatted(.number.precision(.fractionLength(2)))
        if abs(offset) < 0.005 { return loc("The watch matches the reference time.") }
        return locf(offset > 0 ? "The watch is %@ s ahead." : "The watch is %@ s behind.", magnitude)
    }

    private func save(reference: Date, offset: Double) {
        do {
            let session = try TimingService.startSession(for: watch, in: context)
            try TimingService.addMeasurement(
                to: session, referenceTimestamp: reference, watchOffsetSeconds: offset,
                position: isFirstMeasurement ? .unknown : position, wearState: wearState, notes: note, in: context
            )
            step = .saved(rate: session.calculatedRateSecondsPerDay, confidence: session.confidenceLevel)
            Haptics.generic()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

/// A thin ring with sixty marks, heavier at the hours.
private struct DialRing: View {
    var body: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let radius = min(size.width, size.height) / 2 - 1
            context.stroke(Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)),
                           with: .color(.white.opacity(0.35)), lineWidth: 1)
            for mark in 0..<60 {
                let angle = Double(mark) / 60 * 2 * .pi - .pi / 2
                let length: CGFloat = mark == 0 ? 16 : mark % 5 == 0 ? 10 : 4
                var path = Path()
                path.move(to: CGPoint(x: center.x + cos(angle) * (radius - 5), y: center.y + sin(angle) * (radius - 5)))
                path.addLine(to: CGPoint(x: center.x + cos(angle) * (radius - 5 - length), y: center.y + sin(angle) * (radius - 5 - length)))
                context.stroke(path, with: .color(.white.opacity(mark % 5 == 0 ? 0.9 : 0.4)), lineWidth: mark == 0 ? 2 : 1)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Looks up the watch for a router-presented timing sheet.
struct TimingSyncHost: View {
    @Query private var matches: [Watch]

    init(watchID: UUID) {
        _matches = Query(filter: #Predicate<Watch> { $0.id == watchID })
    }

    var body: some View {
        if let watch = matches.first {
            TimingSyncSheet(watch: watch)
        } else {
            ContentUnavailableView("Watch Not Found", systemImage: "clock.badge.questionmark")
                .frame(minWidth: 360, minHeight: 240)
        }
    }
}
