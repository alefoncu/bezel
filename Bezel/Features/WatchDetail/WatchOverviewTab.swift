import SwiftData
import SwiftUI

/// Recent activity and notes. The key numbers live in the header above, not here.
struct WatchOverviewTab: View {
    let watch: Watch
    @Environment(\.modelContext) private var context
    @State private var newNote = ""
    @State private var errorMessage: String?
    @State private var noteToDelete: WatchNote?

    private var recentEvents: [WatchEvent] {
        let kinds = Set(WatchEvent.Kind.allCases).subtracting([.wear, .added, .note])
        return Array(WatchTimeline.events(for: watch, kinds: kinds).prefix(6))
    }

    private var notes: [WatchNote] {
        (watch.noteEntries ?? []).sorted { $0.createdAt > $1.createdAt }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xxl) {
            if watch.ownershipStatus != .dream { WatchWearSection(watch: watch) }

            VStack(alignment: .leading, spacing: Spacing.s) {
                Text("Recent Activity").font(.system(size: 13, weight: .semibold)).accessibilityAddTraits(.isHeader)
                if recentEvents.isEmpty {
                    Text("Nothing recorded yet. Valuations, timing, service and documents will appear here.")
                        .foregroundStyle(.secondary)
                } else {
                    VStack(spacing: 0) {
                        ForEach(recentEvents) { event in
                            EventRow(event: event)
                            if event.id != recentEvents.last?.id { Hairline() }
                        }
                    }
                }
            }

            VStack(alignment: .leading, spacing: Spacing.s) {
                Text("Notes").font(.system(size: 13, weight: .semibold)).accessibilityAddTraits(.isHeader)
                if !watch.notes.isEmpty {
                    Text(watch.notes).textSelection(.enabled)
                }
                ForEach(notes, id: \.id) { note in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(note.createdAt.formatted(date: .abbreviated, time: .omitted))
                            .font(.caption).foregroundStyle(.secondary)
                        Text(note.body).textSelection(.enabled)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contextMenu {
                        Button("Delete Note…", systemImage: "trash", role: .destructive) { noteToDelete = note }
                    }
                }
                HStack(alignment: .top) {
                    TextField("Add a note", text: $newNote, axis: .vertical)
                        .textFieldStyle(.roundedBorder)
                        .lineLimit(1...4)
                    Button("Add", action: addNote)
                        .disabled(newNote.trimmed.isEmpty)
                }
            }
        }
        .confirmationDialog("Delete this note?", isPresented: Binding(get: { noteToDelete != nil }, set: { if !$0 { noteToDelete = nil } }), titleVisibility: .visible) {
            Button("Delete", role: .destructive) { deleteNote() }
        }
        .alert("Couldn't Save", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func addNote() {
        let note = WatchNote(body: newNote.trimmed)
        context.insert(note)
        note.watch = watch
        watch.touch()
        save { newNote = "" }
    }

    private func deleteNote() {
        guard let note = noteToDelete else { return }
        noteToDelete = nil
        context.delete(note)
        watch.touch()
        save {}
    }

    private func save(then onSuccess: () -> Void) {
        do {
            try context.save()
            onSuccess()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
