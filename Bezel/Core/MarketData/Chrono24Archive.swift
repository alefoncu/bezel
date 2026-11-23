import Foundation
import SwiftData

/// Reads the visible model, valuation and photo from a watch detail page saved by Safari.
struct Chrono24Archive: Sendable {
    let title: String
    let reference: String
    let isFollowed: Bool
    let amount: Decimal?
    let currency: String?
    let image: Data?
    let date: Date

    enum ImportError: LocalizedError {
        case invalidArchive, detailRequired, ambiguousWatch

        var errorDescription: String? {
            switch self {
            case .invalidArchive: loc("Choose a Safari web archive from Chrono24.")
            case .detailRequired: loc("Save the individual watch page from Chrono24, then choose that web archive.")
            case .ambiguousWatch: loc("More than one watch matches this brand and reference.")
            }
        }
    }

    static func read(_ url: URL) throws -> Self {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        let values = try url.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
        guard (values.fileSize ?? 0) <= 75_000_000 else { throw ImportError.invalidArchive }
        return try parse(Data(contentsOf: url), date: values.contentModificationDate ?? .now)
    }

    static func parse(_ data: Data, date: Date) throws -> Self {
        guard let archive = try PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any],
              let main = archive["WebMainResource"] as? [String: Any],
              let address = main["WebResourceURL"] as? String,
              let url = URL(string: address), url.scheme == "https",
              let host = url.host?.lowercased(),
              ["chrono24.es", "chrono24.com", "chrono24.co.uk", "chrono24.de", "chrono24.fr", "chrono24.it"].contains(
                host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
              ),
              let bytes = main["WebResourceData"] as? Data,
              let html = String(data: bytes, encoding: .utf8)
        else { throw ImportError.invalidArchive }
        guard url.path == "/user/watch-collection/view-item.htm",
              let heading = capture(#"<h1\b[^>]*class="[^"]*\bwt-itemdetail-title\b[^"]*"[^>]*>(.*?)</h1>"#, in: html),
              let status = capture(#"<a\b[^>]*href="/user/watch-collection/(followed|owned)-watches\.htm"[^>]*class="[^"]*wt-itemdetail-backtooverview-btn"#, in: html)
        else { throw ImportError.detailRequired }

        let title = text(heading)
        guard !title.isEmpty else { throw ImportError.detailRequired }
        let ref = capture(#"<p\b[^>]*>\s*(?:Número de referencia|Reference number|Referenznummer|Numéro de référence|Numero di referenza)\s*</p>\s*<strong\b[^>]*>(.*?)</strong>"#, in: html)
            ?? capture(#"(?:Núm\. ref\.|Ref\. no\.|Ref\. Nr\.):\s*(.*?)</span>"#, in: html)
        let reference = ref.map(text) ?? ""
        let priceText = capture(#"<p\b[^>]*class="[^"]*\bh3 m-y-0\b[^"]*"[^>]*>([^<]+)\s*<button\b[^>]*class="[^"]*wt-itemdetail-showinfo-btn"#, in: html).map(text)
        let price = priceText.flatMap(parsePrice)

        let imageTag = capture(#"(<img\b[^>]*alt="Image 1"[^>]*>)"#, in: html)
        let imageURL = imageTag.flatMap { capture(#"\bsrc="([^"]+)""#, in: $0) }.map(text)
        let resources = archive["WebSubresources"] as? [[String: Any]] ?? []
        let image = resources.first {
            $0["WebResourceURL"] as? String == imageURL &&
                imageURL != nil &&
                ($0["WebResourceMIMEType"] as? String)?.hasPrefix("image/") == true
        }?["WebResourceData"] as? Data

        return Self(title: title, reference: reference == "-" ? "" : reference, isFollowed: status == "followed",
                    amount: price?.amount, currency: price?.currency, image: image, date: min(date, .now))
    }

    private static func parsePrice(_ text: String) -> (amount: Decimal, currency: String)? {
        // Chrono24 renders whole currency units in Watch Collection. The symbol is unambiguous for euros.
        guard let pattern = try? NSRegularExpression(pattern: #"^([0-9][0-9\s.,'’]*)\s*€$"#),
              pattern.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil
        else { return nil }
        let digits = text.filter(\.isASCII).filter(\.isNumber)
        guard let value = Decimal(string: digits), value > 0 else { return nil }
        return (value, "EUR")
    }

    private static func capture(_ pattern: String, in text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive, .dotMatchesLineSeparators]),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let range = Range(match.range(at: 1), in: text) else { return nil }
        return String(text[range])
    }

    private static func text(_ html: String) -> String {
        html.replacingOccurrences(of: "<[^>]*>", with: "", options: .regularExpression)
            .replacingOccurrences(of: "&nbsp;", with: " ")
            .replacingOccurrences(of: "\u{00a0}", with: " ")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#39;", with: "'")
            .replacingOccurrences(of: "&amp;", with: "&")
            .trimmed
    }

    var suggestedBrand: String {
        let multiWord = ["A. Lange & Söhne", "Audemars Piguet", "Baume & Mercier", "Bell & Ross", "Christopher Ward",
                         "Czapek & Cie", "F.P. Journe", "Girard Perregaux", "Grand Seiko", "H. Moser & Cie.",
                         "Laurent Ferrier", "Patek Philippe", "Richard Mille", "Roger Dubuis", "TAG Heuer",
                         "Van Cleef & Arpels", "Vacheron Constantin", "Zenith"]
        return multiWord.first { title.lowercased().hasPrefix($0.lowercased() + " ") }
            .map { String(title.prefix($0.count)) } ?? title.split(separator: " ").first.map(String.init) ?? ""
    }

    var suggestedModel: String { String(title.dropFirst(suggestedBrand.count)).trimmed }

    @MainActor
    func importWatch(brand: String, model: String, reference: String,
                     context: ModelContext, storage: any ImageStorage) throws -> Watch {
        let ownership: OwnershipStatus = isFollowed ? .dream : .owned
        let normalizedReference = Self.identityKey(reference)
        let matches = try context.fetch(FetchDescriptor<Watch>()).filter {
            $0.ownershipStatus == ownership && Self.identityKey($0.brand) == Self.identityKey(brand) &&
                Self.identityKey($0.reference) == normalizedReference && !normalizedReference.isEmpty
        }
        guard matches.count <= 1 else { throw ImportError.ambiguousWatch }
        let watch: Watch
        if let existing = matches.first {
            watch = existing
        } else if isFollowed {
            var draft = DreamWatchDraft(currency: currency ?? CurrencyPreference.stored)
            draft.brand = brand; draft.model = model; draft.reference = reference
            watch = try DreamWatchEditor.create(draft, in: context)
        } else {
            var draft = WatchDraft(currency: currency ?? CurrencyPreference.stored)
            draft.brand = brand; draft.model = model; draft.reference = reference
            watch = try WatchEditor.create(from: draft, in: context)
        }

        if let image, watch.primaryImageFileName == nil {
            let file = try storage.store(imageData: image)
            watch.primaryImageFileName = file
            watch.touch()
            do {
                try context.save()
            } catch {
                watch.primaryImageFileName = nil
                storage.delete(fileName: file)
                throw error
            }
        }
        if let amount, let currency {
            let quote = MarketQuote(value: amount, currency: currency, date: date, source: .chrono24,
                                    sourceDescription: "Chrono24", confidence: nil)
            try MarketValueService.apply(quote, to: watch, in: context)
        }
        return watch
    }

    private static func identityKey(_ text: String) -> String {
        let key = text.lowercased().filter { $0.isLetter || $0.isNumber }
        return key == "bvlgari" ? "bulgari" : key
    }
}
