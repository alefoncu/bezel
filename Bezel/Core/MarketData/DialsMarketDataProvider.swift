import CryptoKit
import Foundation
import ImageIO

actor DialsMarketDataProvider: MarketDataProvider {
    nonisolated let id = "dials"
    nonisolated let displayName = "Dials"

    struct Model: Codable, Sendable {
        struct Group: Codable, Sendable {
            let name: String
            let slug: String
        }

        let name: String
        let referenceNumber: String
        let slug: String
        let thumbnailUrl: URL?
        let brand: Group
        let series: Group

        var page: URL {
            URL(string: "https://dials.co/watches")!
                .appending(component: brand.slug).appending(component: series.slug).appending(component: slug)
        }
    }

    private struct Page: Decodable {
        let data: [Model]
        let totalPages: Int
    }

    private struct Statistics: Decodable {
        let pricedCount: Int
        let currency: String
        let median: Decimal?
    }

    private struct CachedQuote {
        let quote: MarketQuote?
        let expires: Date
    }

    private struct QuoteKey: Hashable {
        let model: URL
        let currency: String
    }

    private struct CachedModel {
        let model: Model?
        let expires: Date
    }

    private static let api = URL(string: "https://api.dials.co/v1")!
    private let session: URLSession
    private let directory: URL
    private var matches: [WatchIdentity: CachedModel] = [:]
    private var lookups: [WatchIdentity: Task<Model?, Error>] = [:]
    private var quotes: [QuoteKey: CachedQuote] = [:]
    private var quoteRequests: [QuoteKey: Task<MarketQuote?, Error>] = [:]
    private var photos: [URL: Task<Data, Error>] = [:]
    private var retryAfter = Date.distantPast

    init(session: URLSession = .shared, directory: URL = URL.cachesDirectory.appending(path: "Bezel/Dials")) {
        self.session = session
        self.directory = directory
    }

    func searchWatch(matching query: String) async throws -> [WatchIdentity] {
        let page: Page = try await request("models", ["q": query, "pageSize": "30"])
        return page.data.map { model in
            let identity = WatchIdentity(brand: model.brand.name, model: model.name, reference: model.referenceNumber)
            matches[identity] = CachedModel(model: model, expires: .now.addingTimeInterval(86_400))
            return identity
        }
    }

    func currentValue(for watch: WatchIdentity) async throws -> MarketQuote? {
        try await currentValue(for: watch, currency: "EUR")
    }

    func currentValue(for watch: WatchIdentity, currency: String) async throws -> MarketQuote? {
        guard let model = try await resolve(watch) else { return nil }
        let key = QuoteKey(model: model.page, currency: currency)
        if let cached = quotes[key], cached.expires > .now { return cached.quote }
        if let existing = quoteRequests[key] { return try await existing.value }

        let task = Task {
            let stats: Statistics = try await self.request("listings/stats", [
                "brand": model.brand.slug, "model": model.slug, "currency": currency
            ])
            guard stats.currency == currency, stats.pricedCount > 0, let median = stats.median, median > 0
            else { return Optional<MarketQuote>.none }
            return MarketQuote(value: median, currency: currency, date: .now, source: .listingMarket,
                               sourceDescription: "Dials", confidence: stats.pricedCount < 3 ? .low : .medium)
        }
        quoteRequests[key] = task
        defer { quoteRequests.removeValue(forKey: key) }
        let quote = try await task.value
        quotes[key] = CachedQuote(quote: quote, expires: .now.addingTimeInterval(60))
        return quote
    }

    func priceHistory(for watch: WatchIdentity, since: Date) async throws -> [MarketQuote] { [] }

    func marketMetadata(for watch: WatchIdentity) async throws -> MarketMetadata? {
        MarketMetadata(providerName: displayName, isLive: true, lastUpdated: nil)
    }

    func catalogPhoto(for watch: WatchIdentity, maxPixelSize: Int) async throws -> CatalogPhoto? {
        guard let model = try await resolve(watch), let url = model.thumbnailUrl,
              url.scheme == "https", url.host == "images.dials.co" else { return nil }
        let file = cacheFile(key: url.absoluteString, extension: "image")
        if let source = CGImageSourceCreateWithURL(file as CFURL, nil),
           let thumbnail = Self.thumbnail(source, size: maxPixelSize) {
            return CatalogPhoto(image: thumbnail, source: model.page)
        }

        let data = try await photoData(at: url)
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let thumbnail = Self.thumbnail(source, size: maxPixelSize) else { return nil }
        store(data, at: file)
        return CatalogPhoto(image: thumbnail, source: model.page)
    }

    private static func thumbnail(_ source: CGImageSource, size: Int) -> CGImage? {
        CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: size,
        ] as CFDictionary)
    }

    private func photoData(at url: URL) async throws -> Data {
        if let task = photos[url] { return try await task.value }
        let task = Task { try await self.download(url, timeout: 15, maxBytes: 10_000_000) }
        photos[url] = task
        defer { photos.removeValue(forKey: url) }
        return try await task.value
    }

    private func resolve(_ watch: WatchIdentity) async throws -> Model? {
        guard !watch.reference.trimmed.isEmpty, !watch.brand.trimmed.isEmpty else { return nil }
        if let cached = matches[watch], cached.expires > .now { return cached.model }
        if let task = lookups[watch] { return try await task.value }

        let task = Task { try await self.lookup(watch) }
        lookups[watch] = task
        defer { lookups.removeValue(forKey: watch) }
        let result = try await task.value
        matches[watch] = CachedModel(model: result, expires: .now.addingTimeInterval(result == nil ? 900 : 86_400))
        return result
    }

    private func lookup(_ watch: WatchIdentity) async throws -> Model? {
        let file = cacheFile(key: [watch.brand, watch.reference, watch.model, watch.dial ?? ""].joined(separator: "|"), extension: "json")
        if let data = try? Data(contentsOf: file), let model = try? JSONDecoder().decode(Model.self, from: data) {
            return model
        }
        let page: Page = try await request("models", ["q": watch.reference.trimmed, "pageSize": "100"])
        guard page.totalPages <= 1, let model = Self.exactModel(for: watch, in: page.data) else { return nil }
        if let data = try? JSONEncoder().encode(model) { store(data, at: file) }
        return model
    }

    static func exactModel(for watch: WatchIdentity, in models: [Model]) -> Model? {
        let reference = normalized(watch.reference)
        guard !reference.isEmpty else { return nil }
        let models = models.filter { brandKey($0.brand.name) == brandKey(watch.brand) }
        let exact = models.filter { normalized($0.referenceNumber) == reference }
        if exact.count == 1 { return exact.first }
        let named = exact.filter { normalized($0.name) == normalized(watch.model) }
        if named.count == 1 { return named.first }

        let variants = exact.isEmpty ? models.filter {
            normalized(String($0.referenceNumber.split(separator: "-").dropLast().joined(separator: "-"))) == reference
        } : exact
        let colors: [String: String] = [
            "negro": "black", "blanco": "white", "azul": "blue", "verde": "green", "plata": "silver",
            "gris": "grey", "marron": "brown", "champan": "champagne",
        ]
        let dial = normalized(watch.dial ?? "")
        guard !dial.isEmpty else { return nil }
        let color = colors[dial] ?? dial
        let matchingDial = variants.filter { model in
            let words = model.name.components(separatedBy: CharacterSet.alphanumerics.inverted).map(normalized)
            return words.contains(color)
        }
        return matchingDial.count == 1 ? matchingDial.first : nil
    }

    private static func brandKey(_ brand: String) -> String {
        let key = normalized(brand)
        return key == "bvlgari" ? "bulgari" : key
    }

    private static func normalized(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .filter { $0.isLetter || $0.isNumber }
    }

    private func cacheFile(key: String, extension ext: String) -> URL {
        let hash = SHA256.hash(data: Data(key.utf8)).map { String(format: "%02x", $0) }.joined()
        return directory.appending(component: "\(hash).\(ext)")
    }

    private func store(_ data: Data, at file: URL) {
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try? data.write(to: file, options: .atomic)
    }

    private func request<Response: Decodable>(_ path: String, _ query: [String: String]) async throws -> Response {
        guard retryAfter <= .now else { throw MarketDataError.unavailable }
        let base = Self.api.appending(path: path)
        let url = base.appending(queryItems: query.sorted { $0.key < $1.key }.map {
            URLQueryItem(name: $0.key, value: $0.value)
        })
        let data = try await download(url, timeout: 12, maxBytes: 1_000_000)
        return try JSONDecoder().decode(Response.self, from: data)
    }

    private func download(_ url: URL, timeout: TimeInterval, maxBytes: Int) async throws -> Data {
        let (data, response) = try await session.data(for: URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData,
                                                                      timeoutInterval: timeout))
        guard let http = response as? HTTPURLResponse else { throw MarketDataError.unavailable }
        if http.statusCode == 429, url.host == Self.api.host {
            let seconds = http.value(forHTTPHeaderField: "Retry-After").flatMap { Double($0) } ?? 60
            retryAfter = Date.now.addingTimeInterval(max(1, seconds))
        }
        guard http.statusCode == 200, data.count <= maxBytes else { throw MarketDataError.unavailable }
        return data
    }
}
