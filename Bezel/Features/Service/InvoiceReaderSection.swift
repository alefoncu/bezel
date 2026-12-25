import SwiftUI
import UniformTypeIdentifiers

/// "Fill from a document": reads an invoice on the Mac and proposes values for the form. Nothing is saved until the user does.
struct InvoiceReaderSection: View {
    let onExtracted: (ExtractedService, URL) -> Void

    @State private var isPicking = false
    @State private var isWorking = false
    @State private var message: String?
    @State private var errorMessage: String?

    var body: some View {
        if OnDeviceAI.isAvailable {
            Section {
                HStack {
                    Button("Read an Invoice…", systemImage: "doc.text.magnifyingglass") { isPicking = true }
                        .disabled(isWorking)
                    if isWorking { ProgressView().controlSize(.small) }
                }
                if let message { Label(message, systemImage: "checkmark.circle").foregroundStyle(.secondary) }
                if let errorMessage { Label(errorMessage, systemImage: "exclamationmark.triangle").foregroundStyle(Theme.soon) }
            } header: {
                Text("Fill from a Document")
            } footer: {
                Text("Reads a PDF, photo or text file with Apple Intelligence, entirely on this Mac, and fills the form. Check every field before saving.")
            }
            .fileImporter(isPresented: $isPicking, allowedContentTypes: [.pdf, .image, .plainText]) { result in
                guard case .success(let url) = result else { return }
                Task { await read(url) }
            }
        }
    }

    private func read(_ url: URL) async {
        isWorking = true
        message = nil
        errorMessage = nil
        defer { isWorking = false }
        do {
            let text = try await DocumentText.read(from: url)
            let extracted = try await ServiceInvoiceExtractor.extract(from: text)
            onExtracted(extracted, url)
            message = String(format: loc("Filled from “%@”. Review before saving."), url.lastPathComponent)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
