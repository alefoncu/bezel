import PDFKit
import Vision
import AppKit
import Foundation

/// Reads the text of a PDF, image or plain-text file on the Mac (PDF text layer first, then on-device OCR).
enum DocumentText {
    enum ReadError: LocalizedError {
        case unreadable
        var errorDescription: String? { loc("No readable text was found in that file.") }
    }

    static func read(from url: URL) async throws -> String {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }

        if url.pathExtension.lowercased() == "pdf", let document = PDFDocument(url: url) {
            if let text = document.string?.trimmed, text.count > 20 { return text }
            // A scanned PDF has no text layer: recognise the first pages.
            var pages: [String] = []
            for index in 0..<min(document.pageCount, 3) {
                guard let page = document.page(at: index) else { continue }
                let image = page.thumbnail(of: CGSize(width: 1600, height: 2200), for: .mediaBox)
                if let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) { pages.append(try await recognise(cg)) }
            }
            let joined = pages.joined(separator: "\n").trimmed
            if !joined.isEmpty { return joined }
            throw ReadError.unreadable
        }
        if let image = NSImage(contentsOf: url), let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) {
            let text = try await recognise(cg).trimmed
            if !text.isEmpty { return text }
            throw ReadError.unreadable
        }
        if let text = try? String(contentsOf: url, encoding: .utf8), !text.trimmed.isEmpty { return text }
        throw ReadError.unreadable
    }

    private static func recognise(_ image: CGImage) async throws -> String {
        try await withCheckedThrowingContinuation { continuation in
            let request = VNRecognizeTextRequest { request, error in
                if let error { continuation.resume(throwing: error); return }
                let lines = (request.results as? [VNRecognizedTextObservation])?.compactMap { $0.topCandidates(1).first?.string } ?? []
                continuation.resume(returning: lines.joined(separator: "\n"))
            }
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            DispatchQueue.global(qos: .userInitiated).async {
                do { try VNImageRequestHandler(cgImage: image).perform([request]) }
                catch { continuation.resume(throwing: error) }
            }
        }
    }
}
