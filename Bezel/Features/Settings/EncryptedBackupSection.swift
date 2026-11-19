import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Encrypted export, and a way to check any backup before relying on it. Lives in Settings ▸ Data & Backup.
struct EncryptedBackupSection: View {
    let watches: [Watch]
    @Environment(\.modelContext) private var context
    @Environment(\.services) private var services

    private enum Prompt: Identifiable {
        case newPassphrase
        case openPassphrase(Data)
        var id: String { switch self { case .newPassphrase: "new"; case .openPassphrase: "open" } }
    }

    @State private var prompt: Prompt?
    @State private var exportFile: ExportFile?
    @State private var isExporting = false
    @State private var isPickingFile = false
    @State private var status: String?
    @State private var errorMessage: String?
    @State private var pending: (backup: CollectionBackup, manifest: BackupManifest)?

    var body: some View {
        Section {
            Button("Export Encrypted Backup…", systemImage: "lock.doc") { prompt = .newPassphrase }
                .disabled(watches.isEmpty)
            Button("Check or Restore a Backup…", systemImage: "checkmark.shield") { isPickingFile = true }
            if let status { Label(status, systemImage: "checkmark.circle").foregroundStyle(.secondary) }
        } header: {
            Text("Protected Backup")
        } footer: {
            Text("An encrypted backup is locked with a passphrase that only you know. It can't be opened without it, and it can't be recovered if forgotten. Every backup is read back after saving so you know what it holds.")
        }
        .sheet(item: $prompt) { prompt in
            switch prompt {
            case .newPassphrase:
                PassphraseSheet(title: loc("Protect Backup"), confirm: true, actionTitle: loc("Export")) { passphrase in
                    try export(passphrase: passphrase)
                }
            case .openPassphrase(let data):
                PassphraseSheet(title: loc("Unlock Backup"), confirm: false, actionTitle: loc("Unlock")) { passphrase in
                    try inspect(data, passphrase: passphrase)
                }
            }
        }
        .fileExporter(isPresented: $isExporting, document: exportFile, contentType: .data, defaultFilename: BackupExport.defaultName() + ".bezelbackup") { result in
            switch result {
            case .success(let url): status = String(format: loc("Saved “%@”."), url.lastPathComponent)
            case .failure(let error): errorMessage = error.localizedDescription
            }
        }
        .fileImporter(isPresented: $isPickingFile, allowedContentTypes: [.data, .json]) { result in
            pick(result)
        }
        .alert("Backup Verified", isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }), presenting: pending?.manifest) { _ in
            Button("Restore Missing Watches") { restorePending() }
            Button("Close", role: .cancel) {}
        } message: { manifest in
            Text("Made \(manifest.exportedAt.formatted(date: .abbreviated, time: .shortened)). It holds \(manifest.summary) Restoring only adds watches that aren't already in your collection.")
        }
        .alert("Couldn't Open Backup", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    // MARK: Actions

    private func export(passphrase: String) throws {
        let plain = try CollectionBackup.make(from: watches).encoded()
        let sealed = try BackupVault.seal(plain, passphrase: passphrase)
        // Read it back before offering it, so a backup that can't be opened is never handed over.
        let check = try BackupVerifier.manifest(of: sealed, passphrase: passphrase)
        exportFile = ExportFile(data: sealed)
        status = String(format: loc("Verified: %@"), check.manifest.summary)
        prompt = nil
        isExporting = true
    }

    private func pick(_ result: Result<URL, Error>) {
        do {
            let url = try result.get()
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            let data = try Data(contentsOf: url)
            if BackupVault.isEncrypted(data) {
                prompt = .openPassphrase(data)
            } else {
                pending = try BackupVerifier.manifest(of: data, passphrase: nil)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func inspect(_ data: Data, passphrase: String) throws {
        pending = try BackupVerifier.manifest(of: data, passphrase: passphrase)
        prompt = nil
    }

    private func restorePending() {
        guard let backup = pending?.backup else { return }
        pending = nil
        do {
            let summary = try CollectionRestore.restore(backup, into: context)
            status = summary.restored == 1 ? loc("Restored 1 watch.") : String(format: loc("Restored %lld watches."), summary.restored)
            Task { await ReminderService.syncAll(in: context, scheduler: services.notifications) }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

/// Asks for a passphrase (twice when creating one). The action may throw; its message is shown in place.
struct PassphraseSheet: View {
    let title: String
    let confirm: Bool
    let actionTitle: String
    let action: (String) throws -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var passphrase = ""
    @State private var repeated = ""
    @State private var errorMessage: String?

    private var isValid: Bool {
        passphrase.count >= BackupVault.minimumPassphraseLength && (!confirm || passphrase == repeated)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.l) {
            Text(title).font(.title2.weight(.semibold)).accessibilityAddTraits(.isHeader)
            SecureField("Passphrase", text: $passphrase)
            if confirm {
                SecureField("Repeat passphrase", text: $repeated)
                Text("At least 8 characters. If you forget it, the backup can't be opened by anyone, including us.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if let errorMessage { Text(errorMessage).font(.callout).foregroundStyle(.red) }
            HStack {
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Spacer()
                Button(actionTitle) { submit() }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                    .disabled(!isValid)
            }
        }
        .padding(Spacing.xl)
        .frame(width: 380)
    }

    private func submit() {
        do { try action(passphrase) }
        catch { errorMessage = error.localizedDescription }
    }
}
