import Foundation
import SwiftData

/// Additional photographs. The primary image is `Watch.primaryImageFileName`.
@Model
final class WatchPhoto {
    var id: UUID = UUID()
    var fileName: String = ""
    var caption: String = ""
    var sortOrder: Int = 0
    var createdAt: Date = Date.now
    var watch: Watch?

    init(fileName: String, sortOrder: Int = 0) {
        self.fileName = fileName
        self.sortOrder = sortOrder
    }
}
