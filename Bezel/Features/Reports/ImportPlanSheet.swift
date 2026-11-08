import SwiftUI

/// Shows what a CSV import would do before anything is saved.
struct ImportPlanSheet: View {
    let plan: CSVImporter.Plan
    let onImport: () -> Void
    let onCancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            Text("Import Watches").font(.title2.weight(.semibold))
            Text(summary).foregroundStyle(.secondary)
            if !plan.unrecognizedColumns.isEmpty {
                Label("Ignored columns: \(plan.unrecognizedColumns.joined(separator: ", "))", systemImage: "info.circle")
                    .font(.callout).foregroundStyle(.secondary)
            }
            List(plan.entries) { entry in
                HStack(alignment: .firstTextBaseline) {
                    Image(systemName: icon(entry)).foregroundStyle(color(entry)).frame(width: 18)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(entry.label)
                        if let detail = detail(entry) { Text(detail).font(.caption).foregroundStyle(.secondary) }
                    }
                    Spacer()
                    Text("Row \(entry.id)").font(.caption).foregroundStyle(.tertiary)
                }
                .accessibilityElement(children: .combine)
            }
            .frame(minHeight: 180)
            HStack {
                Spacer()
                Button("Cancel", role: .cancel, action: onCancel).keyboardShortcut(.cancelAction)
                Button(plan.readyCount == 1 ? loc("Import 1 Watch") : "Import \(plan.readyCount) Watches", action: onImport)
                    .keyboardShortcut(.defaultAction)
                    .disabled(plan.readyCount == 0)
            }
        }
        .padding(Spacing.xl)
        .frame(minWidth: 520, idealWidth: 560, minHeight: 360, idealHeight: 440)
    }

    private var summary: String {
        var parts = ["\(plan.readyCount) ready to import"]
        if plan.duplicateCount > 0 { parts.append("\(plan.duplicateCount) already in your collection (skipped)") }
        if plan.failedCount > 0 { parts.append("\(plan.failedCount) with problems (skipped)") }
        return parts.joined(separator: ", ") + "."
    }

    private func icon(_ entry: CSVImporter.Entry) -> String {
        switch entry.outcome {
        case .ready: "checkmark.circle.fill"
        case .duplicate: "equal.circle"
        case .failed: "exclamationmark.triangle.fill"
        }
    }

    private func color(_ entry: CSVImporter.Entry) -> Color {
        switch entry.outcome {
        case .ready: .green
        case .duplicate: .secondary
        case .failed: .orange
        }
    }

    private func detail(_ entry: CSVImporter.Entry) -> String? {
        switch entry.outcome {
        case .ready: nil
        case .duplicate: loc("Already in your collection.")
        case .failed(let message): message
        }
    }
}
