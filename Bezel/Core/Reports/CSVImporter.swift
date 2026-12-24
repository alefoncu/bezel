import Foundation
import SwiftData

/// Reads a spreadsheet export (CSV) into watches. It understands this app's own Collection Summary export,
/// so a file written by Reports can be read back, and the common English and Spanish column names, with
/// commas, semicolons or tabs as separators. Nothing is written until the user has seen the preview.
enum CSVImporter {
    struct Entry: Identifiable {
        enum Outcome {
            case ready(WatchDraft, status: OwnershipStatus)
            case duplicate
            case failed(String)
        }
        let id: Int          // 1-based spreadsheet row, counting the header as row 1
        let label: String
        let outcome: Outcome
    }

    struct Plan {
        var entries: [Entry]
        var unrecognizedColumns: [String]
        var readyCount: Int { entries.filter { if case .ready = $0.outcome { true } else { false } }.count }
        var duplicateCount: Int { entries.filter { if case .duplicate = $0.outcome { true } else { false } }.count }
        var failedCount: Int { entries.filter { if case .failed = $0.outcome { true } else { false } }.count }
    }

    enum ImportError: LocalizedError {
        case empty
        case missingColumns
        var errorDescription: String? {
            switch self {
            case .empty: loc("The file is empty.")
            case .missingColumns: loc("The file needs at least a Brand column and a Model column in its first row.")
            }
        }
    }

    // MARK: Analyze

    @MainActor
    static func analyze(_ text: String, existing: [Watch], defaultCurrency: String, now: Date = .now) throws -> Plan {
        let table = parse(text)
        guard let header = table.first, table.count > 0 else { throw ImportError.empty }
        var columns: [Field: Int] = [:]
        var unknown: [String] = []
        for (index, name) in header.enumerated() {
            let key = normalize(name)
            if key.isEmpty { continue }
            if let field = Field.aliases[key] { if columns[field] == nil { columns[field] = index } } else { unknown.append(name) }
        }
        guard columns[.brand] != nil, columns[.model] != nil else { throw ImportError.missingColumns }

        var known = Set(existing.map { identity($0.brand, $0.model, $0.reference, $0.serialNumber ?? "") })
        // A file without serial numbers (our own Collection Summary) can only be matched on the rest.
        let owned = Set(existing.map { identity($0.brand, $0.model, $0.reference, "") })
        var entries: [Entry] = []
        for (offset, row) in table.dropFirst().enumerated() {
            let number = offset + 2
            if row.allSatisfy({ $0.trimmingCharacters(in: .whitespaces).isEmpty }) { continue }
            func cell(_ field: Field) -> String {
                guard let index = columns[field], index < row.count else { return "" }
                return row[index].trimmingCharacters(in: .whitespacesAndNewlines)
            }
            let brand = unquote(cell(.brand)), model = unquote(cell(.model))
            let label = [brand, model].filter { !$0.isEmpty }.joined(separator: " ")
            func fail(_ message: String) { entries.append(Entry(id: number, label: label.isEmpty ? locf("Row %lld", number) : label, outcome: .failed(message))) }
            if brand.isEmpty || model.isEmpty { fail(loc("Brand and model are required.")); continue }

            var draft = WatchDraft(currency: defaultCurrency)
            draft.brand = brand; draft.model = model; draft.reference = unquote(cell(.reference))
            draft.serialNumber = unquote(cell(.serial)); draft.nickname = unquote(cell(.nickname))
            draft.notes = unquote(cell(.notes))

            if !cell(.year).isEmpty {
                guard let year = Int(cell(.year)) else { fail(locf("The year “%@” isn't a number.", cell(.year))); continue }
                draft.productionYear = year
            }
            let priceCell = cell(.price), valueCell = cell(.value)
            if let code = currencyCode(in: cell(.currency)) ?? currencyCode(in: priceCell) ?? currencyCode(in: valueCell) { draft.currency = code }
            if !priceCell.isEmpty {
                guard let price = decimal(priceCell) else { fail(locf("The purchase price “%@” isn't a number.", priceCell)); continue }
                draft.purchasePrice = price
            }
            if !valueCell.isEmpty {
                guard let value = decimal(valueCell) else { fail(locf("The value “%@” isn't a number.", valueCell)); continue }
                draft.currentEstimatedValue = value
            }
            if !cell(.purchaseDate).isEmpty {
                guard let date = date(cell(.purchaseDate)) else { fail(locf("The date “%@” isn't a date (use yyyy-mm-dd or dd/mm/yyyy).", cell(.purchaseDate))); continue }
                draft.hasPurchaseDate = true; draft.purchaseDate = date
            }
            if let movement = match(MovementType.self, cell(.movement)) { draft.movementType = movement }
            draft.purchasedFrom = unquote(cell(.purchasedFrom))
            let status = match(OwnershipStatus.self, cell(.status)) ?? .owned

            do { try draft.validate(now: now) } catch { fail(error.localizedDescription); continue }
            if status == .dream, let value = draft.currentEstimatedValue, value <= 0 { fail(loc("The estimated value must be greater than zero.")); continue }

            let key = identity(brand, model, draft.reference, draft.serialNumber)
            if known.contains(key) || (draft.serialNumber.trimmingCharacters(in: .whitespaces).isEmpty && owned.contains(key)) { entries.append(Entry(id: number, label: label, outcome: .duplicate)); continue }
            known.insert(key)
            entries.append(Entry(id: number, label: label, outcome: .ready(draft, status: status)))
        }
        return Plan(entries: entries, unrecognizedColumns: unknown)
    }

    // MARK: Commit

    /// Creates the watches in one go; if anything fails nothing from this import is kept.
    @MainActor
    @discardableResult
    static func commit(_ plan: Plan, in context: ModelContext, now: Date = .now) throws -> Int {
        var created: [Watch] = []
        do {
            for entry in plan.entries {
                guard case .ready(let draft, let status) = entry.outcome else { continue }
                if status == .dream {
                    var dream = DreamWatchDraft(currency: draft.currency)
                    dream.brand = draft.brand; dream.model = draft.model; dream.reference = draft.reference
                    dream.productionYear = draft.productionYear; dream.estimatedValue = draft.currentEstimatedValue
                    dream.notes = draft.notes
                    created.append(try DreamWatchEditor.create(dream, in: context, now: now))
                } else {
                    let watch = try WatchEditor.create(from: draft, in: context, now: now)
                    if status != .owned {
                        watch.ownershipStatus = status
                        if status == .archived { watch.archivedAt = now }
                        try context.save()
                    }
                    created.append(watch)
                }
            }
        } catch {
            for watch in created { context.delete(watch) }
            try? context.save()
            throw error
        }
        return created.count
    }

    // MARK: Columns

    private enum Field: Hashable {
        case brand, model, reference, serial, nickname, year, price, value, currency, purchaseDate, purchasedFrom, status, movement, notes

        static let aliases: [String: Field] = {
            let table: [Field: [String]] = [
                .brand: ["brand", "marca", "manufacturer"],
                .model: ["model", "modelo"],
                .reference: ["reference", "referencia", "ref", "reference number"],
                .serial: ["serial number", "serial", "numero de serie", "n de serie"],
                .nickname: ["nickname", "apodo"],
                .year: ["year", "production year", "ano", "ano de produccion"],
                .price: ["purchase price", "price", "precio de compra", "precio"],
                .value: ["estimated value", "current value", "value", "valor estimado", "valor actual", "valor"],
                .currency: ["currency", "purchase currency", "moneda", "moneda de compra", "divisa"],
                .purchaseDate: ["purchase date", "date", "fecha de compra", "fecha"],
                .purchasedFrom: ["purchased from", "seller", "vendedor", "comprado a"],
                .status: ["status", "ownership", "estado"],
                .movement: ["movement", "movement type", "movimiento"],
                .notes: ["notes", "notas", "comments", "comentarios"],
            ]
            var result: [String: Field] = [:]
            for (field, names) in table { for name in names { result[name] = field } }
            return result
        }()
    }

    private static func normalize(_ name: String) -> String {
        name.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
            .replacingOccurrences(of: "º", with: "").replacingOccurrences(of: ".", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func identity(_ brand: String, _ model: String, _ reference: String, _ serial: String) -> String {
        [brand, model, reference, serial].map { $0.trimmingCharacters(in: .whitespaces).lowercased() }.joined(separator: "\u{1F}")
    }

    /// Undoes the leading apostrophe the CSV writer adds so spreadsheets never run text as a formula.
    private static func unquote(_ text: String) -> String {
        guard text.count > 1, text.first == "'", let second = text.dropFirst().first, "=+-@".contains(second) else { return text }
        return String(text.dropFirst())
    }

    private static func match<E: CaseIterable & RawRepresentable & TitledEnum>(_ type: E.Type, _ text: String) -> E? where E.RawValue == String {
        let key = normalize(text)
        guard !key.isEmpty else { return nil }
        return E.allCases.first { normalize($0.rawValue) == key || normalize($0.title) == key }
            ?? spanishStatus(key).flatMap { name in E.allCases.first { $0.rawValue == name } }
    }

    private static func spanishStatus(_ key: String) -> String? {
        ["propio": "owned", "en coleccion": "owned", "deseado": "dream", "sonado": "dream", "vendido": "sold", "archivado": "archived",
         "automatico": "automatic", "manual": "manual", "cuarzo": "quartz"][key]
    }

    // MARK: Values

    private static let symbols: [Character: String] = ["€": "EUR", "$": "USD", "£": "GBP", "¥": "JPY"]

    private static func currencyCode(in text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        if let symbol = trimmed.first(where: { symbols[$0] != nil }) { return symbols[symbol] }
        let letters = trimmed.filter(\.isLetter).uppercased()
        return letters.count == 3 && Locale.commonISOCurrencyCodes.contains(letters) ? letters : nil
    }

    /// Accepts 12500, 12,500.50, 12.500,50, "12.500 €" and "6800". A lone separator followed by exactly three
    /// digits is a thousands separator (watch prices are whole units); otherwise it is a decimal point.
    static func decimal(_ text: String) -> Decimal? {
        var s = text.filter { $0.isNumber || $0 == "." || $0 == "," || $0 == "-" }
        guard !s.isEmpty, s.filter({ $0 == "-" }).count <= 1, !s.dropFirst().contains("-") else { return nil }
        let dots = s.filter { $0 == "." }.count, commas = s.filter { $0 == "," }.count
        if dots > 0 && commas > 0 {
            let decimalSeparator: Character = (s.lastIndex(of: ".")! > s.lastIndex(of: ",")!) ? "." : ","
            let thousands: Character = decimalSeparator == "." ? "," : "."
            s = s.filter { $0 != thousands }.replacingOccurrences(of: String(decimalSeparator), with: ".")
        } else if dots + commas > 0 {
            let separator: Character = dots > 0 ? "." : ","
            let parts = s.split(separator: separator, omittingEmptySubsequences: false)
            if parts.count > 2 || (parts.count == 2 && parts[1].count == 3) {
                s = s.filter { $0 != separator }
            } else {
                s = s.replacingOccurrences(of: String(separator), with: ".")
            }
        }
        return Decimal(string: s, locale: Locale(identifier: "en_US_POSIX"))
    }

    private static func date(_ text: String) -> Date? {
        let formats = ["yyyy-MM-dd", "dd/MM/yyyy", "d/M/yyyy", "dd-MM-yyyy", "dd.MM.yyyy"]
        for format in formats {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = format
            formatter.isLenient = false
            if let date = formatter.date(from: text) { return date }
        }
        return nil
    }

    // MARK: Parsing

    /// RFC 4180 with an automatic separator (comma, semicolon or tab) and an optional byte-order mark.
    static func parse(_ text: String) -> [[String]] {
        var source = Array(text.unicodeScalars)
        if source.first == "\u{FEFF}" { source.removeFirst() }
        let delimiter = detectDelimiter(source)
        var rows: [[String]] = [], row: [String] = [], field = String.UnicodeScalarView()
        var quoted = false, any = false
        var i = 0
        func endField() { row.append(String(field)); field = String.UnicodeScalarView(); any = true }
        func endRow() { endField(); rows.append(row); row = []; any = false }
        while i < source.count {
            let c = source[i]
            if quoted {
                if c == "\"" {
                    if i + 1 < source.count, source[i + 1] == "\"" { field.append(c); i += 1 } else { quoted = false }
                } else { field.append(c) }
            } else if c == "\"" { quoted = true; any = true }
            else if c == delimiter { endField() }
            else if c == "\r" { endRow(); if i + 1 < source.count, source[i + 1] == "\n" { i += 1 } }
            else if c == "\n" { endRow() }
            else { field.append(c); any = true }
            i += 1
        }
        if any || !field.isEmpty { endRow() }
        return rows
    }

    private static func detectDelimiter(_ source: [Unicode.Scalar]) -> Unicode.Scalar {
        var counts: [Unicode.Scalar: Int] = [",": 0, ";": 0, "\t": 0]
        var quoted = false
        for c in source {
            if c == "\"" { quoted.toggle() }
            else if !quoted, c == "\n" { break }
            else if !quoted, counts[c] != nil { counts[c]! += 1 }
        }
        return counts.max { $0.value < $1.value }.flatMap { $0.value > 0 ? $0.key : nil } ?? ","
    }
}
