import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Everything the File menu does with data: export, import, save and restore. It lives behind the main
/// window, so no screen is needed for it. Each file panel sits on its own view: SwiftUI only honours one
/// importer and one exporter per view.
struct DataFlows: View {
    @Bindable var router: AppRouter
    @Environment(\.services) private var services
    @Environment(\.modelContext) private var context
    @Query(sort: [SortDescriptor(\Watch.brand), SortDescriptor(\Watch.model)]) private var watches: [Watch]

    @State private var file: ExportFile?
    @State private var contentType: UTType = .commaSeparatedText
    @State private var defaultName = ""
    @State private var isExporting = false
    @State private var isImportingCSV = false
    @State private var isSaving = false
    @State private var isRestoring = false
    @State private var importPlan: CSVImporter.Plan?
    @State private var notice: String?
    @State private var errorMessage: String?

    var body: some View {
        ZStack {
            Color.clear
                .fileExporter(isPresented: $isExporting, document: file, contentType: contentType, defaultFilename: defaultName) { result in
                    if case .failure(let error) = result { errorMessage = error.localizedDescription }
                }
            Color.clear
                .fileImporter(isPresented: $isImportingCSV, allowedContentTypes: [.commaSeparatedText, .tabSeparatedText, .plainText]) { readCSV($0) }
            Color.clear.modifier(SaveBackupFlow(watches: watches, isAsking: $isSaving, status: $notice))
            Color.clear.modifier(RestoreBackupFlow(isPickingFile: $isRestoring, status: $notice))
        }
        .frame(width: 0, height: 0)
        .onChange(of: router.dataRequest) { _, request in
            guard let request else { return }
            router.dataRequest = nil
            perform(request)
        }
        .sheet(isPresented: Binding(get: { importPlan != nil }, set: { if !$0 { importPlan = nil } })) {
            if let plan = importPlan {
                ImportPlanSheet(plan: plan, onImport: { commitImport(plan) }, onCancel: { importPlan = nil })
            }
        }
        .alert("Done", isPresented: Binding(get: { notice != nil }, set: { if !$0 { notice = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(notice ?? "")
        }
        .alert("Couldn't Complete", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func perform(_ request: DataRequest) {
        if watches.isEmpty, request.needsWatches {
            errorMessage = loc("There are no watches to export yet.")
            return
        }
        switch request {
        case .exportSummary: exportCSV(.collectionSummary)
        case .exportInsurance: exportCSV(.insuranceInventory)
        case .exportPDF:
            export(CollectionPDF.render(watches: watches, imageStorage: services.imageStorage), as: .pdf,
                   named: "\(loc("Insurance Report")) \(CSV.date(.now))")
        case .importCSV: isImportingCSV = true
        case .saveBackup: isSaving = true
        case .restoreBackup: isRestoring = true
        }
    }

    private func exportCSV(_ kind: ReportKind) {
        export(Data(ReportBuilder.csv(kind, watches: watches).utf8), as: .commaSeparatedText,
               named: "\(kind.fileName) \(CSV.date(.now))")
    }

    private func export(_ data: Data, as type: UTType, named name: String) {
        file = ExportFile(data: data)
        contentType = type
        defaultName = name
        isExporting = true
    }

    private func readCSV(_ result: Result<URL, Error>) {
        do {
            let url = try result.get()
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            let data = try Data(contentsOf: url)
            guard let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) else {
                errorMessage = loc("The file isn't readable text.")
                return
            }
            importPlan = try CSVImporter.analyze(text, existing: watches, defaultCurrency: CurrencyPreference.stored)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func commitImport(_ plan: CSVImporter.Plan) {
        importPlan = nil
        do {
            let count = try CSVImporter.commit(plan, in: context)
            notice = count == 1 ? loc("Imported 1 watch.") : locf("Imported %lld watches.", count)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
