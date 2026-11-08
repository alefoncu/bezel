import Foundation

/// Sidebar destinations. Raw values are persisted (startup section), so keep them stable.
enum AppSection: String, CaseIterable, Identifiable, Hashable, Codable, Sendable {
    case overview, myWatches, dreamCollection
    case timing, maintenance, documents
    case insights, reports

    var id: String { rawValue }

    var title: String {
        switch self {
        case .overview: loc("Overview")
        case .myWatches: loc("My Watches")
        case .dreamCollection: loc("Dream Collection")
        case .timing: loc("Timing")
        case .maintenance: loc("Maintenance")
        case .documents: loc("Documents")
        case .insights: loc("Insights")
        case .reports: loc("Reports")
        }
    }

    var systemImage: String {
        switch self {
        case .overview: "chart.line.uptrend.xyaxis"
        case .myWatches: "clock"
        case .dreamCollection: "sparkles"
        case .timing: "gauge.with.needle"
        case .maintenance: "wrench.and.screwdriver"
        case .documents: "doc.text"
        case .insights: "chart.bar.xaxis"
        case .reports: "doc.richtext"
        }
    }

    var group: SidebarGroup {
        switch self {
        case .overview, .myWatches, .dreamCollection: .collection
        case .timing, .maintenance, .documents: .watchHealth
        case .insights, .reports: .analysis
        }
    }
}

enum SidebarGroup: String, CaseIterable, Identifiable {
    case collection, watchHealth, analysis

    var id: String { rawValue }

    var title: String {
        switch self {
        case .collection: loc("Collection")
        case .watchHealth: loc("Watch Health")
        case .analysis: loc("Analysis")
        }
    }

    var sections: [AppSection] {
        AppSection.allCases.filter { $0.group == self }
    }
}
