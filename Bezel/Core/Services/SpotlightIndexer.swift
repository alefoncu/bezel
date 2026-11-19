import CoreSpotlight
import Foundation
import UniformTypeIdentifiers

/// Makes watches findable from Spotlight (brand, model, reference, nickname). Prices and values are never indexed.
@MainActor
enum SpotlightIndexer {
    static let domain = "com.chronocomparador.watches"

    static var isEnabled: Bool {
        UserDefaults.standard.object(forKey: SettingsKey.spotlightEnabled) as? Bool ?? true
    }

    static func item(for watch: Watch) -> CSSearchableItem {
        let attributes = CSSearchableItemAttributeSet(contentType: .content)
        attributes.title = watch.displayName
        attributes.displayName = watch.displayName
        attributes.contentDescription = [watch.reference, watch.nickname, watch.movementName]
            .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
        attributes.keywords = [watch.brand, watch.model, watch.reference, watch.nickname].compactMap { $0 }.filter { !$0.isEmpty } + ["watch", "reloj"]
        return CSSearchableItem(uniqueIdentifier: watch.id.uuidString, domainIdentifier: domain, attributeSet: attributes)
    }

    /// Replaces the index with the current collection. Archived and sold watches are left out.
    static func reindex(_ watches: [Watch]) async {
        let index = CSSearchableIndex.default()
        guard isEnabled else {
            try? await index.deleteSearchableItems(withDomainIdentifiers: [domain])
            return
        }
        let items = watches.filter { $0.ownershipStatus == .owned || $0.ownershipStatus == .dream }.map(item(for:))
        try? await index.deleteSearchableItems(withDomainIdentifiers: [domain])
        if !items.isEmpty { try? await index.indexSearchableItems(items) }
    }

    static func removeAll() async {
        try? await CSSearchableIndex.default().deleteSearchableItems(withDomainIdentifiers: [domain])
    }

    /// The watch a Spotlight result stands for.
    static func watchID(from activity: NSUserActivity) -> UUID? {
        (activity.userInfo?[CSSearchableItemActivityIdentifier] as? String).flatMap(UUID.init(uuidString:))
    }
}
