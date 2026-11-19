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

    var body: some View {
        NavigationStack {
            VStack(spacing: Spacing.xl) {
                switch step {
                case .ready: ready
                case .captured(let reference): captured(reference)
                case .saved(let rate, let confidence): saved(rate: rate, confidence: confidence)
                }
            }
            .padding(Spacing.xl)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .navigationTitle(title)
            .navigationSubtitle(watch.displayName)
            .toolbar {
                if case .saved = step {} else {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                }
            }
            .alert("Couldn't Save", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
        .frame(minWidth: 480, idealWidth: 520, minHeight: 420)
        .nativeTouchBar(touchBarLayout)
        .onAppear { position = isFirstMeasurement ? .unknown : defaultPosition }
    }

    private var touchBarLayout: TouchBarLayout {
        var controls: [TouchBarControl] = []
        var defaults: [String] = []
        switch step {
        case .ready:
            controls = [
                .button("cancel", loc("Cancel")) { dismiss() },
                TouchBarControl(id: "clock", title: loc("Reference time"), kind: .clock),
                .button("primary", loc("SYNC"), symbol: "scope", prominent: true) { capture() },
            ]
            defaults = ["cancel", TouchBarLayout.space, "clock", "primary", TouchBarLayout.space]
        case .captured(let reference):
            controls = [
                .button("cancel", loc("Cancel")) { dismiss() },
                .button("retake", loc("Retake"), symbol: "arrow.counterclockwise") { step = .ready },
                .button("primary", loc("Save Measurement"), symbol: "checkmark", prominent: true) {
                    save(reference: reference, offset: TimingEngine.offset(atReference: reference))
                },
            ]
            defaults = ["cancel", TouchBarLayout.space, "retake", "primary", TouchBarLayout.space]
        case .saved:
            controls = [.button("primary", loc("Done"), symbol: "checkmark", prominent: true) { dismiss() }]
            defaults = [TouchBarLayout.space, "primary", TouchBarLayout.space]
        }
        return TouchBarLayout(id: "measurement", controls: controls, defaults: defaults,
                              principal: "primary", customizable: false, enabled: errorMessage == nil)
    }

    // MARK: Steps

    private var ready: some View {
        VStack(spacing: Spacing.xl) {
            VStack(spacing: Spacing.s) {
                Text("Wait until the second hand reaches 12.")
                    .font(.title3.weight(.medium))
                Text(isFirstMeasurement
                     ? loc("Press SYNC at that instant. This first measurement is your starting point.")
                     : loc("Press SYNC at that instant, as you did last time."))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            TimelineView(.periodic(from: .now, by: 0.05)) { timeline in
                Text(timeline.date.formatted(.dateTime.hour().minute().second().secondFraction(.fractional(2))))
                    .font(.system(size: 44, weight: .light, design: .monospaced))
                    .monospacedDigit()
                    .accessibilityLabel("Reference time")
            }

            Button {
                capture()
            } label: {
                Text("SYNC")
                    .font(.system(size: 28, weight: .semibold))
                    .frame(width: 220, height: 56)
            }
            .buttonStyle(.borderedProminent)
            .keyboardShortcut(.defaultAction)
            .accessibilityHint("Press when the second hand reaches 12. Return also works.")

            Text("Human timing is accurate to about a quarter of a second, so take measurements hours or days apart. This isn't a substitute for a watchmaker's equipment.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 380)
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
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 44))
                .foregroundStyle(.green)
                .accessibilityHidden(true)
            Text("Measurement saved.").font(.title3.weight(.medium))
            Text("Take another measurement later to calculate the watch's rate more accurately.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            if let rate {
                Text("Session so far: \(TimingRateFormatter.string(secondsPerDay: rate)) (\(confidence.title.lowercased()) confidence)")
                    .font(.callout.monospacedDigit())
            }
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
        return offset > 0 ? "The watch is \(magnitude) s ahead." : "The watch is \(magnitude) s behind."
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
