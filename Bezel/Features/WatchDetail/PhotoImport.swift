import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Adds file-picker and drag-and-drop photo import to a view, with failure reporting.
struct PhotoImportModifier: ViewModifier {
    let watch: Watch
    @Binding var isImporting: Bool
    /// When true the first imported file becomes the primary photo; otherwise files are added to the gallery
    /// (the first still becomes primary if the watch has none).
    let makeFirstPrimary: Bool

    @Environment(\.modelContext) private var context
    @Environment(\.services) private var services
    @State private var message: String?

    func body(content: Content) -> some View {
        content
            .fileImporter(isPresented: $isImporting, allowedContentTypes: [.image], allowsMultipleSelection: true) { result in
                switch result {
                case .success(let urls): importPhotos(urls)
                case .failure(let error): message = error.localizedDescription
                }
            }
            .dropDestination(for: URL.self) { urls, _ in
                importPhotos(urls)
                return !urls.isEmpty
            }
            .alert("Photo Import", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(message ?? "")
            }
    }

    private func importPhotos(_ urls: [URL]) {
        do {
            let result = try WatchPhotoService.importPhotos(
                urls, for: watch, makeFirstPrimary: makeFirstPrimary,
                storage: services.imageStorage, context: context
            )
            message = result.failureMessage
        } catch {
            message = error.localizedDescription
        }
    }
}

extension View {
    func photoImport(for watch: Watch, isImporting: Binding<Bool>, makeFirstPrimary: Bool) -> some View {
        modifier(PhotoImportModifier(watch: watch, isImporting: isImporting, makeFirstPrimary: makeFirstPrimary))
    }
}
