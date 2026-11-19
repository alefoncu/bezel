import SwiftUI

/// A short on-device summary of the collection, written only when asked. Hidden where Apple Intelligence isn't available.
struct CollectionSummaryCard: View {
    let facts: String
    let mode: CollectionNarrator.Mode
    var title: LocalizedStringKey = "Summary"

    @State private var text: String?
    @State private var isWorking = false
    @State private var errorMessage: String?

    var body: some View {
        if OnDeviceAI.isAvailable {
            VStack(alignment: .leading, spacing: Spacing.s) {
                HStack {
                    Label(title, systemImage: "apple.intelligence").font(.headline)
                    Spacer()
                    Button(text == nil ? "Write Summary" : "Rewrite") { Task { await run() } }
                        .disabled(isWorking)
                    if isWorking { ProgressView().controlSize(.small) }
                }
                if let text { Text(text).textSelection(.enabled).sensitive() }
                if let errorMessage { Text(errorMessage).font(.caption).foregroundStyle(.orange) }
                Text("Written on this Mac from the figures shown here. It can make mistakes; it isn't financial advice.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            .padding(Spacing.l)
            .glassEffect(.regular, in: .rect(cornerRadius: 14))
            .onChange(of: facts) { text = nil }
        }
    }

    private func run() async {
        isWorking = true
        errorMessage = nil
        defer { isWorking = false }
        do { text = try await CollectionNarrator.narrate(facts: facts, mode: mode) }
        catch { errorMessage = error.localizedDescription }
    }
}
