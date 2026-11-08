import SwiftData
import SwiftUI

/// Logs a wear for a day other than today (or adds times and a note). One entry per watch per day.
struct WearLogSheet: View {
    let watch: Watch
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var date = Date.now
    @State private var hasStart = false
    @State private var hasEnd = false
    @State private var start = Calendar.current.date(bySettingHour: 8, minute: 0, second: 0, of: .now) ?? .now
    @State private var end = Calendar.current.date(bySettingHour: 18, minute: 0, second: 0, of: .now) ?? .now
    @State private var notes = ""
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    DatePicker("Day", selection: $date, in: ...Date.now, displayedComponents: .date)
                    Toggle("Start time", isOn: $hasStart)
                    if hasStart { DatePicker("Started", selection: $start, displayedComponents: .hourAndMinute) }
                    Toggle("End time", isOn: $hasEnd)
                    if hasEnd { DatePicker("Ended", selection: $end, displayedComponents: .hourAndMinute) }
                    TextField("Note", text: $notes, axis: .vertical).lineLimit(1...4)
                } footer: {
                    if WearService.isWorn(watch, on: date) {
                        Text("This watch is already logged for that day. Saving updates that entry.")
                    } else {
                        Text("Times are optional. Whole days are enough.")
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Log Wear")
            .navigationSubtitle(watch.displayName)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).keyboardShortcut(.defaultAction)
                }
            }
            .alert("Couldn't Save", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
        .frame(minWidth: 420, idealWidth: 460, minHeight: 300)
        .nativeDialogTouchBar("wearLog", confirmTitle: loc("Save"), canConfirm: errorMessage == nil,
                              cancel: { dismiss() }, confirm: save)
    }

    private func save() {
        let calendar = Calendar.current
        func onDay(_ time: Date) -> Date {
            let parts = calendar.dateComponents([.hour, .minute], from: time)
            return calendar.date(bySettingHour: parts.hour ?? 0, minute: parts.minute ?? 0, second: 0, of: date) ?? time
        }
        do {
            try WearService.wear(watch, on: date, start: hasStart ? onDay(start) : nil, end: hasEnd ? onDay(end) : nil,
                                 notes: notes.nilIfBlank, in: context)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

struct WearLogHost: View {
    @Query private var matches: [Watch]

    init(watchID: UUID) {
        _matches = Query(filter: #Predicate<Watch> { $0.id == watchID })
    }

    var body: some View {
        if let watch = matches.first {
            WearLogSheet(watch: watch)
        } else {
            ContentUnavailableView("Watch Not Found", systemImage: "clock.badge.questionmark").frame(minWidth: 360, minHeight: 240)
        }
    }
}
