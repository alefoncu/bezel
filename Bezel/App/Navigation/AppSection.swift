import Foundation

/// Sidebar destinations. Raw values are persisted (startup section), so keep them stable.
enum AppSection: String, CaseIterable, Identifiable, Hashable, Codable, Sendable {
    case overview, myWatches, dreamCollection
    case timing, maintenance, documents
    case insights

    var id: String { rawValue }

    var title: String {
        switch self {
        case .overview: loc("Today")
        case .myWatches: loc("Watches")
        case .dreamCollection: loc("Dream Collection")
        case .timing: loc("Timing")
        case .maintenance: loc("Care")
        case .documents: loc("Documents")
        case .insights: loc("Insights")
        }
    }

    var systemImage: String {
        switch self {
        case .overview: "sun.max"
        case .myWatches: "watch.analog"
        case .dreamCollection: "sparkles"
        case .timing: "gauge.with.needle"
        case .maintenance: "wrench.and.screwdriver"
        case .documents: "doc.text"
        case .insights: "chart.bar.xaxis"
        }
    }

    /// The three everyday places, first in the sidebar. The library rows sit below them.
    static let primary: [AppSection] = [.overview, .myWatches, .maintenance]
    /// Screens offered in the View menu besides the three everyday ones.
    static let secondary: [AppSection] = [.documents, .insights, .timing]

    /// The sidebar row to highlight while this screen is showing.
    var sidebarRow: AppSection? {
        switch self {
        case .overview, .myWatches, .maintenance, .dreamCollection, .documents, .insights: self
        case .timing: .maintenance
        }
    }
}
