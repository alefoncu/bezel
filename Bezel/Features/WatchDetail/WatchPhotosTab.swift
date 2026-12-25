import SwiftData
import SwiftUI

struct WatchPhotosTab: View {
    let watch: Watch
    @Environment(\.modelContext) private var context
    @Environment(\.services) private var services
    @State private var isImporting = false
    @State private var errorMessage: String?
    @State private var pendingRemoval: PendingRemoval?

    private enum PendingRemoval: Identifiable {
        case primary
        case additional(WatchPhoto)
        var id: String {
            switch self {
            case .primary: "primary"
            case .additional(let photo): photo.id.uuidString
            }
        }
    }

    private var additional: [WatchPhoto] {
        (watch.photos ?? []).sorted { $0.sortOrder < $1.sortOrder }
    }

    private let columns = [GridItem(.adaptive(minimum: 180, maximum: 300), spacing: Spacing.l)]

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.l) {
            HStack {
                Text("Photos").font(.headline).accessibilityAddTraits(.isHeader)
                Spacer()
                Button("Add Photos…", systemImage: "plus") { isImporting = true }
            }

            if watch.primaryImageFileName == nil && additional.isEmpty {
                VStack(spacing: Spacing.s) {
                    Image(systemName: "photo.on.rectangle.angled").font(.largeTitle).foregroundStyle(.secondary)
                    Text("No photos yet").font(.headline).accessibilityAddTraits(.isHeader)
                    Text("Drop image files here, or choose Add Photos. Your photos stay on this Mac.")
                        .foregroundStyle(.secondary).multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity, minHeight: 220)
                .background(Theme.surface, in: .rect(cornerRadius: Theme.plateRadius))
            } else {
                LazyVGrid(columns: columns, alignment: .leading, spacing: Spacing.l) {
                    if let primary = watch.primaryImageFileName {
                        tile(fileName: primary, isPrimary: true)
                            .contextMenu {
                                Button("Remove Primary Photo…", systemImage: "trash", role: .destructive) {
                                    pendingRemoval = .primary
                                }
                            }
                    }
                    ForEach(additional, id: \.id) { photo in
                        tile(fileName: photo.fileName, isPrimary: false)
                            .contextMenu {
                                Button("Make Primary", systemImage: "star") { makePrimary(photo) }
                                Button("Remove Photo…", systemImage: "trash", role: .destructive) {
                                    pendingRemoval = .additional(photo)
                                }
                            }
                    }
                }
            }
        }
        .photoImport(for: watch, isImporting: $isImporting, makeFirstPrimary: false)
        .confirmationDialog(
            loc("Remove this photo?"),
            isPresented: Binding(get: { pendingRemoval != nil }, set: { if !$0 { pendingRemoval = nil } }),
            titleVisibility: .visible
        ) {
            Button("Remove", role: .destructive) { confirmRemoval() }
        } message: {
            Text("The image file is deleted from this Mac. This can't be undone.")
        }
        .alert("Couldn't Update Photos", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func tile(fileName: String, isPrimary: Bool) -> some View {
        WatchImageView(fileName: fileName, maxPixelSize: 700)
            .aspectRatio(1, contentMode: .fit)
            .clipShape(.rect(cornerRadius: Theme.plateRadius))
            .overlay(alignment: .topLeading) {
                if isPrimary {
                    Label("Primary", systemImage: "star.fill")
                        .font(.caption.weight(.medium))
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .background(.regularMaterial, in: .capsule)
                        .padding(Spacing.s)
                }
            }
            .accessibilityElement()
            .accessibilityLabel(isPrimary ? loc("Primary photo") : loc("Photo"))
    }

    private func makePrimary(_ photo: WatchPhoto) {
        run { try WatchPhotoService.makePrimary(photo, for: watch, context: context) }
    }

    private func confirmRemoval() {
        guard let removal = pendingRemoval else { return }
        pendingRemoval = nil
        switch removal {
        case .primary:
            run { try WatchPhotoService.removePrimary(for: watch, storage: services.imageStorage, context: context) }
        case .additional(let photo):
            run { try WatchPhotoService.remove(photo, storage: services.imageStorage, context: context) }
        }
    }

    private func run(_ work: () throws -> Void) {
        do { try work() } catch { errorMessage = error.localizedDescription }
    }
}
