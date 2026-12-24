import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// The one way to save a backup: everything, photos and documents included, with an optional passphrase.
/// Used by the File menu and by Settings.
struct SaveBackupFlow: ViewModifier {
    let watches: [Watch]
    @Binding var isAsking: Bool
    @Binding var status: String?

    @Environment(\.services) private var services
    @State private var file: ExportFile?
    @State private var note = ""
    @State private var isExporting = false
    @State private var isProtected = false
    @State private var errorMessage: String?

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $isAsking, onDismiss: { isExporting = file != nil }) {
                SaveBackupSheet { try prepare(passphrase: $0) }
            }
            .fileExporter(isPresented: $isExporting, document: file, contentType: isProtected ? .data : .json,
                          defaultFilename: BackupExport.defaultName() + (isProtected ? ".bezelbackup" : "")) { result in
                switch result {
                case .success(let url): status = locf("Saved “%@”.", url.lastPathComponent) + note
                case .failure(let error): errorMessage = error.localizedDescription
                }
                file = nil
            }
            .alert("Couldn't Export", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
    }

    private func prepare(passphrase: String?) throws {
        var backup = CollectionBackup.make(from: watches)
        backup.attachFiles(imageStorage: services.imageStorage, documentStorage: services.documents)
        var data = try backup.encoded()
        if let passphrase {
            data = try BackupVault.seal(data, passphrase: passphrase)
        }
        // Read it back before offering it, so a backup that can't be opened is never handed over.
        _ = try BackupVerifier.manifest(of: data, passphrase: passphrase)
        note = backup.missingFileCount > 0 ? " " + locf("Files that couldn't be read and aren't in it: %lld.", backup.missingFileCount) : ""
        isProtected = passphrase != nil
        file = ExportFile(data: data)
    }
}

private struct SaveBackupSheet: View {
    let prepare: (String?) throws -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var protect = false
    @State private var passphrase = ""
    @State private var repeated = ""
    @State private var errorMessage: String?

    private var isValid: Bool {
        !protect || (passphrase.count >= BackupVault.minimumPassphraseLength && passphrase == repeated)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.l) {
            Text("Save a Backup").font(.title2.weight(.semibold)).accessibilityAddTraits(.isHeader)
            Text("Your whole collection, with photos and documents, in one file.").foregroundStyle(.secondary)
            Toggle("Protect with a passphrase", isOn: $protect)
            if protect {
                SecureField("Passphrase", text: $passphrase)
                SecureField("Repeat passphrase", text: $repeated)
                Text("At least 8 characters. If you forget it, the backup can't be opened by anyone, including us.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if let errorMessage { Text(errorMessage).font(.callout).foregroundStyle(.red) }
            HStack {
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Spacer()
                Button("Save…") {
                    do {
                        try prepare(protect ? passphrase : nil)
                        dismiss()
                    } catch {
                        errorMessage = error.localizedDescription
                    }
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
                .disabled(!isValid)
            }
        }
        .padding(Spacing.xl)
        .frame(width: 400)
    }
}

/// The one way to restore: reads any backup (old or new, protected or not), shows what it holds, then adds
/// what is missing.
struct RestoreBackupFlow: ViewModifier {
    @Binding var isPickingFile: Bool
    @Binding var status: String?

    @Environment(\.modelContext) private var context
    @Environment(\.services) private var services

    private struct Locked: Identifiable {
        let id = UUID()
        let data: Data
    }
    private typealias Opened = (backup: CollectionBackup, manifest: BackupManifest)

    @State private var locked: Locked?
    @State private var unlocked: Opened?
    @State private var pending: Opened?
    @State private var errorMessage: String?

    func body(content: Content) -> some View {
        content
            .fileImporter(isPresented: $isPickingFile, allowedContentTypes: [.data, .json]) { pick($0) }
            .sheet(item: $locked, onDismiss: { pending = unlocked; unlocked = nil }) { item in
                PassphraseSheet(title: loc("Unlock Backup"), actionTitle: loc("Unlock")) { passphrase in
                    unlocked = try BackupVerifier.manifest(of: item.data, passphrase: passphrase)
                    locked = nil
                }
            }
            .alert("Restore Backup?", isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }), presenting: pending?.backup) { backup in
                Button("Restore") { restore(backup) }
                Button("Cancel", role: .cancel) {}
            } message: { backup in
                Text(description(of: backup))
            }
            .alert("Couldn't Open Backup", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
    }

    private func description(of backup: CollectionBackup) -> String {
        let manifest = BackupManifest(backup)
        let files = backup.files.map { locf("Photos and document files inside: %lld.", $0.count) }
            ?? loc("It doesn't include photos or document files.")
        return [
            locf("Made %@. It holds %@", manifest.exportedAt.formatted(date: .abbreviated, time: .shortened), manifest.summary),
            files,
            loc("Restoring only adds what's missing; nothing is overwritten."),
        ].joined(separator: " ")
    }

    private func pick(_ result: Result<URL, Error>) {
        do {
            let url = try result.get()
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            let data = try Data(contentsOf: url)
            if BackupVault.isEncrypted(data) {
                locked = Locked(data: data)
            } else {
                pending = try BackupVerifier.manifest(of: data, passphrase: nil)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func restore(_ backup: CollectionBackup) {
        do {
            let summary = try CollectionRestore.restore(backup, into: context)
            let files = try CollectionRestore.restoreFiles(of: backup, in: context, imageStorage: services.imageStorage,
                                                           documentStorage: services.documents)
            var parts = [summary.restored == 1 ? loc("Restored 1 watch.") : locf("Restored %lld watches.", summary.restored)]
            if summary.skipped > 0 { parts.append(locf("%lld already present.", summary.skipped)) }
            if files.written > 0 { parts.append(locf("Files restored: %lld.", files.written)) }
            if files.missing > 0 { parts.append(locf("Files still missing: %lld.", files.missing)) }
            status = parts.joined(separator: " ")
            Task { await ReminderService.syncAll(in: context, scheduler: services.notifications) }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

/// Asks for the passphrase of a protected backup. The action may throw; its message is shown in place.
struct PassphraseSheet: View {
    let title: String
    let actionTitle: String
    let action: (String) throws -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var passphrase = ""
    @State private var errorMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.l) {
            Text(title).font(.title2.weight(.semibold)).accessibilityAddTraits(.isHeader)
            SecureField("Passphrase", text: $passphrase)
            if let errorMessage { Text(errorMessage).font(.callout).foregroundStyle(.red) }
            HStack {
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Spacer()
                Button(actionTitle) {
                    do { try action(passphrase) } catch { errorMessage = error.localizedDescription }
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
                .disabled(passphrase.isEmpty)
            }
        }
        .padding(Spacing.xl)
        .frame(width: 380)
    }
}
