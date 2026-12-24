import AppKit
import CoreGraphics
import Foundation

/// The insurance report: one row per owned watch with its photo, serial number, purchase price, estimated
/// and insured values. No gains: an insurer needs to know what is covered, not how the investment went.
/// Totals are kept per currency and never converted, because converting would invent numbers.
@MainActor
enum CollectionPDF {
    private static let pageSize = CGSize(width: 595, height: 842)         // A4 in points
    private static let margin: CGFloat = 48
    private static let rowHeight: CGFloat = 46
    private static let photoSize: CGFloat = 36

    static func render(watches: [Watch], imageStorage: (any ImageStorage)? = nil, now: Date = .now) -> Data {
        // A PDF is always read on white, so every colour has to resolve against the light appearance,
        // also when the app is in Dark Mode (otherwise the text comes out white on white).
        var result = Data()
        NSAppearance(named: .aqua)?.performAsCurrentDrawingAppearance {
            result = pages(watches: watches, imageStorage: imageStorage, now: now)
        }
        return result
    }

    private static func pages(watches: [Watch], imageStorage: (any ImageStorage)?, now: Date) -> Data {
        let owned = watches.filter { $0.ownershipStatus == .owned }
            .sorted { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending }
        let data = NSMutableData()
        var box = CGRect(origin: .zero, size: pageSize)
        guard let consumer = CGDataConsumer(data: data as CFMutableData),
              let context = CGContext(consumer: consumer, mediaBox: &box, [kCGPDFContextTitle as String: loc("Insurance Report")] as CFDictionary)
        else { return Data() }

        var pageNumber = 0
        var y: CGFloat = 0
        func newPage() {
            if pageNumber > 0 { footer(context, page: pageNumber); context.endPDFPage() }
            context.beginPDFPage(nil)
            pageNumber += 1
            // Work in a top-left origin like a layout tool.
            context.translateBy(x: 0, y: pageSize.height)
            context.scaleBy(x: 1, y: -1)
            y = margin
        }

        newPage()
        y = header(context, count: owned.count, watches: owned, now: now, y: y)
        y = columnTitles(context, y: y)
        if owned.isEmpty {
            draw(loc("There are no watches in the collection yet."), in: CGRect(x: margin, y: y + 8, width: pageSize.width - 2 * margin, height: 20), size: 12, color: .secondaryLabelColor, context: context)
        }
        for watch in owned {
            if y + rowHeight > pageSize.height - margin - 20 {
                newPage()
                y = columnTitles(context, y: y)
            }
            row(context, watch: watch, imageStorage: imageStorage, y: y)
            y += rowHeight
        }
        footer(context, page: pageNumber)
        context.endPDFPage()
        context.closePDF()
        return data as Data
    }

    // MARK: Pieces

    private static let columns: [(title: String, x: CGFloat, width: CGFloat, align: NSTextAlignment)] = [
        (loc("Watch"), margin + 48, 200, .left), (loc("Year"), margin + 252, 40, .right),
        (loc("Purchase"), margin + 286, 70, .right), (loc("Estimated"), margin + 360, 70, .right), (loc("Insured"), margin + 434, 65, .right),
    ]

    private static func header(_ context: CGContext, count: Int, watches: [Watch], now: Date, y: CGFloat) -> CGFloat {
        var y = y
        let width = pageSize.width - 2 * margin
        draw(loc("Insurance Report"), in: CGRect(x: margin, y: y, width: width, height: 30), size: 24, weight: .semibold, context: context)
        y += 32
        let subtitle = "\(String(format: loc(count == 1 ? "%lld watch" : "%lld watches"), count)) · \(now.formatted(date: .long, time: .omitted))"
        draw(subtitle, in: CGRect(x: margin, y: y, width: width, height: 16), size: 11, color: .secondaryLabelColor, context: context)
        y += 26

        // Totals per currency, only from watches that have the figures.
        for currency in Set(watches.map(\.valuationCurrency)).sorted() {
            let group = watches.filter { $0.valuationCurrency == currency }
            let value = group.compactMap(\.currentEstimatedValue).reduce(0, +)
            let money = MoneyFormatter(currencyCode: currency)
            let insured = group.compactMap(\.insuranceValue).reduce(0, +)
            let uninsured = group.filter { $0.insuranceValue == nil }.count
            var line = locf("Insured value %@", money.string(from: insured)) + "  ·  " + locf("Estimated value %@", money.string(from: value))
            if uninsured > 0 { line += "  ·  " + locf("Without insured value: %lld", uninsured) }
            if group.count != watches.count { line += "  ·  \(currency)" }
            draw(line, in: CGRect(x: margin, y: y, width: width, height: 18), size: 13, weight: .medium, context: context)
            y += 20
        }
        if Set(watches.map(\.valuationCurrency)).count > 1 {
            draw(loc("Currencies are shown separately and are not converted."), in: CGRect(x: margin, y: y, width: width, height: 14), size: 9, color: .secondaryLabelColor, context: context)
            y += 16
        }
        return y + 12
    }

    private static func columnTitles(_ context: CGContext, y: CGFloat) -> CGFloat {
        for column in columns {
            draw(column.title.uppercased(), in: CGRect(x: column.x, y: y, width: column.width, height: 12), size: 8, weight: .semibold, color: .secondaryLabelColor, align: column.align, context: context)
        }
        context.setStrokeColor(NSColor.separatorColor.cgColor)
        context.setLineWidth(0.5)
        context.move(to: CGPoint(x: margin, y: y + 16)); context.addLine(to: CGPoint(x: pageSize.width - margin, y: y + 16)); context.strokePath()
        return y + 22
    }

    private static func row(_ context: CGContext, watch: Watch, imageStorage: (any ImageStorage)?, y: CGFloat) {
        if let name = watch.primaryImageFileName, let image = imageStorage?.thumbnail(fileName: name, maxPixelSize: 160) {
            let rect = CGRect(x: margin, y: y + 4, width: photoSize, height: photoSize)
            context.saveGState()
            context.translateBy(x: 0, y: rect.minY * 2 + rect.height); context.scaleBy(x: 1, y: -1)   // images draw upright
            context.clip(to: rect)
            let scale = max(rect.width / CGFloat(image.width), rect.height / CGFloat(image.height))
            let w = CGFloat(image.width) * scale, h = CGFloat(image.height) * scale
            context.draw(image, in: CGRect(x: rect.midX - w / 2, y: rect.midY - h / 2, width: w, height: h))
            context.restoreGState()
        } else {
            context.setFillColor(NSColor.quaternaryLabelColor.cgColor)
            context.fill(CGRect(x: margin, y: y + 4, width: photoSize, height: photoSize))
        }
        let c = columns
        draw(watch.displayName, in: CGRect(x: c[0].x, y: y + 5, width: c[0].width, height: 14), size: 10.5, weight: .semibold, context: context)
        let detail = [watch.reference, watch.serialNumber.map { "S/N \($0)" }].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
        draw(detail, in: CGRect(x: c[0].x, y: y + 21, width: c[0].width, height: 12), size: 8.5, color: .secondaryLabelColor, context: context)

        draw(watch.productionYear.map(String.init) ?? "—", in: CGRect(x: c[1].x, y: y + 13, width: c[1].width, height: 14), size: 10, align: .right, context: context)
        let purchase = watch.purchasePrice.map { MoneyFormatter(currencyCode: watch.purchaseCurrency).string(from: $0) } ?? "—"
        draw(purchase, in: CGRect(x: c[2].x, y: y + 13, width: c[2].width, height: 14), size: 10, align: .right, context: context)
        let value = watch.currentEstimatedValue.map { MoneyFormatter(currencyCode: watch.valuationCurrency).string(from: $0) } ?? "—"
        draw(value, in: CGRect(x: c[3].x, y: y + 13, width: c[3].width, height: 14), size: 10, weight: .medium, align: .right, context: context)
        let insured = watch.insuranceValue.map { MoneyFormatter(currencyCode: watch.valuationCurrency).string(from: $0) } ?? "—"
        draw(insured, in: CGRect(x: c[4].x, y: y + 13, width: c[4].width, height: 14), size: 10, weight: .medium, align: .right, context: context)
        context.setStrokeColor(NSColor.separatorColor.withAlphaComponent(0.5).cgColor)
        context.setLineWidth(0.25)
        context.move(to: CGPoint(x: margin, y: y + rowHeight - 1)); context.addLine(to: CGPoint(x: pageSize.width - margin, y: y + rowHeight - 1)); context.strokePath()
    }

    private static func footer(_ context: CGContext, page: Int) {
        draw(loc("Bezel · Estimated values are your own estimates, not appraisals.") + "   \(page)",
             in: CGRect(x: margin, y: pageSize.height - margin + 8, width: pageSize.width - 2 * margin, height: 12), size: 8, color: .secondaryLabelColor, align: .right, context: context)
    }

    private static func draw(_ text: String, in rect: CGRect, size: CGFloat, weight: NSFont.Weight = .regular,
                             color: NSColor = .labelColor, align: NSTextAlignment = .left, context: CGContext) {
        let style = NSMutableParagraphStyle()
        style.alignment = align
        style.lineBreakMode = .byTruncatingTail
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: size, weight: weight),
            .foregroundColor: color.usingColorSpace(.sRGB) ?? color,
            .paragraphStyle: style,
        ]
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)
        NSAttributedString(string: text, attributes: attributes).draw(with: rect, options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
        NSGraphicsContext.restoreGraphicsState()
    }
}
