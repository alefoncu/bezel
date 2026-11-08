import SwiftUI
import UniformTypeIdentifiers

/// A file the user is about to save: CSV text or a JSON backup.
struct ExportFile: FileDocument {
    static var readableContentTypes: [UTType] { [.commaSeparatedText, .json, .pdf] }

    var data: Data

    init(data: Data) { self.data = data }
    init(text: String) { data = Data(text.utf8) }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

enum BackupExport {
    @MainActor
    static func file(for watches: [Watch], now: Date = .now) throws -> ExportFile {
        ExportFile(data: try CollectionBackup.make(from: watches, now: now).encoded())
    }

    static func defaultName(now: Date = .now) -> String {
        "Bezel Backup \(CSV.date(now))"
    }
}
