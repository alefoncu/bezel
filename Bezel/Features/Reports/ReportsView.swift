import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Structured exports of the collection. Files are plain CSV and JSON, so the data is never locked in.
struct ReportsView: View {
    @Bindable var router: AppRouter
    @Environment(\.services) private var services
    @Environment(\.modelContext) private var context
    @Query(sort: [SortDescriptor(\Watch.brand), SortDescriptor(\Watch.model)]) private var watches: [Watch]

    @State private var file: ExportFile?
    @State private var contentType: UTType = .commaSeparatedText
    @State private var defaultName = loc("Report")
    @State private var isExporting = false
    @State private var statusMessage: String?
    @State private var errorMessage: String?
    private enum IncomingKind { case csv, backup }
    @State private var incoming: IncomingKind = .csv
    @State private var isImporting = false
    @State private var importPlan: CSVImporter.Plan?
    @State private var pendingBackup: CollectionBackup?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.xl) {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text("Reports").font(.title2.weight(.semibold)).accessibilityAddTraits(.isHeader)
                    Text("Export your collection as spreadsheets or a full backup. Files are saved where you choose and never leave this Mac unless you send them.")
                        .foregroundStyle(.secondary)
                }

                if watches.isEmpty {
                    NoWatchesView(router: router, showsImport: false)
                        .frame(maxWidth: .infinity, minHeight: 240)
                    bringInSection
                } else {
                    VStack(spacing: 0) {
                        ForEach(ReportKind.allCases) { kind in
                            reportRow(title: kind.title, detail: kind.summary, systemImage: "tablecells", action: loc("Export CSV…")) {
                                exportCSV(kind)
                            }
                            Divider()
                        }
                        reportRow(title: loc("Collection Report (PDF)"), detail: loc("A printable list of the watches you own with photos, purchase prices and estimated values. Handy for insurers or advisors."),
                                  systemImage: "doc.richtext", action: loc("Export PDF…")) { exportPDF() }
                        Divider()
                        reportRow(title: loc("Full Backup"), detail: loc("Everything in one JSON file: watches, valuations, timing, service, wear, documents and notes. Photo and document files stay in the app's folders."),
                                  systemImage: "externaldrive", action: loc("Export Backup…")) { exportBackup() }
                    }
                    if let statusMessage {
                        Label(statusMessage, systemImage: "checkmark.circle").foregroundStyle(.secondary)
                    }
                    bringInSection
                }
            }
            .padding(Spacing.xl)
            .frame(maxWidth: 760, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .fileExporter(isPresented: $isExporting, document: file, contentType: contentType, defaultFilename: defaultName) { result in
            switch result {
            case .success(let url): statusMessage = "Saved “\(url.lastPathComponent)”."
            case .failure(let error): errorMessage = error.localizedDescription
            }
        }
        .fileImporter(isPresented: $isImporting, allowedContentTypes: incoming == .csv ? [.commaSeparatedText, .tabSeparatedText, .plainText] : [.json]) { result in
            handleImport(result)
        }
        .sheet(isPresented: Binding(get: { importPlan != nil }, set: { if !$0 { importPlan = nil } })) {
            if let plan = importPlan {
                ImportPlanSheet(plan: plan, onImport: { commitImport(plan) }, onCancel: { importPlan = nil })
            }
        }
        .alert("Restore Backup?", isPresented: Binding(get: { pendingBackup != nil }, set: { if !$0 { pendingBackup = nil } }), presenting: pendingBackup) { backup in
            Button("Restore") { restore(backup) }
            Button("Cancel", role: .cancel) {}
        } message: { backup in
            Text("This backup holds \(backup.watches.count) \(backup.watches.count == 1 ? "watch" : "watches") from \(backup.exportedAt.formatted(date: .abbreviated, time: .omitted)). Watches already in your collection are left as they are; only missing ones are added. Photos and document files aren't part of the backup.")
        }
        .alert("Couldn't Export", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
        .onChange(of: router.isExportingBackup, initial: true) { _, requested in
            guard requested else { return }
            router.isExportingBackup = false
            exportBackup()
        }
    }

    private func reportRow(title: String, detail: String, systemImage: String, action: String, perform: @escaping () -> Void) -> some View {
        HStack(alignment: .top, spacing: Spacing.m) {
            Image(systemName: systemImage).foregroundStyle(.secondary).frame(width: 24).padding(.top, 2)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(detail).font(.callout).foregroundStyle(.secondary)
            }
            Spacer(minLength: Spacing.l)
            Button(action, action: perform)
                .accessibilityLabel("\(action.replacingOccurrences(of: "…", with: "")) \(title)")
        }
        .padding(.vertical, Spacing.m)
        .accessibilityElement(children: .contain)
    }

    private var bringInSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Bring In Data").font(.headline).padding(.bottom, Spacing.s)
            reportRow(title: loc("Import from a Spreadsheet"), detail: loc("Add watches from a CSV file. Columns are matched by name (Brand, Model, Reference, Year, Purchase Price…); you'll see a preview first."),
                      systemImage: "square.and.arrow.down", action: loc("Import CSV…")) { incoming = .csv; isImporting = true }
            Divider()
            reportRow(title: loc("Restore a Backup"), detail: loc("Read a Full Backup file made by this app. Existing watches are never overwritten."),
                      systemImage: "arrow.counterclockwise", action: loc("Restore Backup…")) { incoming = .backup; isImporting = true }
        }
    }

    private func handleImport(_ result: Result<URL, Error>) {
        do {
            let url = try result.get()
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            let data = try Data(contentsOf: url)
            switch incoming {
            case .csv:
                guard let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) else {
                    errorMessage = loc("The file isn't readable text.")
                    return
                }
                importPlan = try CSVImporter.analyze(text, existing: watches, defaultCurrency: CurrencyPreference.stored)
            case .backup:
                if BackupVault.isEncrypted(data) {
                    errorMessage = loc("This backup is encrypted. Open it from Settings ▸ Data & Backup ▸ Check or Restore a Backup.")
                    return
                }
                pendingBackup = try CollectionRestore.load(data)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func commitImport(_ plan: CSVImporter.Plan) {
        importPlan = nil
        do {
            let count = try CSVImporter.commit(plan, in: context)
            statusMessage = count == 1 ? loc("Imported 1 watch.") : "Imported \(count) watches."
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func restore(_ backup: CollectionBackup) {
        pendingBackup = nil
        do {
            let summary = try CollectionRestore.restore(backup, into: context)
            var message = summary.restored == 1 ? loc("Restored 1 watch.") : "Restored \(summary.restored) watches."
            if summary.skipped > 0 { message += " \(summary.skipped) already present." }
            if !summary.photoFileNames.isEmpty || !summary.documentFileNames.isEmpty { message += " Photo and document files aren't included in the backup, so they may show as missing." }
            statusMessage = message
            Task { await ReminderService.syncAll(in: context, scheduler: services.notifications) }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func exportCSV(_ kind: ReportKind) {
        file = ExportFile(text: ReportBuilder.csv(kind, watches: watches, documentStorage: services.documents))
        contentType = .commaSeparatedText
        defaultName = "\(kind.fileName) \(CSV.date(.now))"
        isExporting = true
    }

    private func exportPDF() {
        file = ExportFile(data: CollectionPDF.render(watches: watches, imageStorage: services.imageStorage))
        contentType = .pdf
        defaultName = "Collection Report \(CSV.date(.now))"
        isExporting = true
    }

    private func exportBackup() {
        do {
            file = try BackupExport.file(for: watches)
            contentType = .json
            defaultName = BackupExport.defaultName()
            isExporting = true
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
