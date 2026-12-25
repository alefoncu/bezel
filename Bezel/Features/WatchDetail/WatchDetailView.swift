import SwiftData
import SwiftUI

enum WatchDetailTab: String, CaseIterable, Identifiable {
    case overview, value, care, files

    var id: String { rawValue }

    var title: String {
        switch self {
        case .overview: loc("Summary")
        case .value: loc("Value")
        case .care: loc("Care")
        case .files: loc("Files")
        }
    }

    var systemImage: String {
        switch self {
        case .overview: "clock"
        case .value: "chart.line.uptrend.xyaxis"
        case .care: "wrench.and.screwdriver"
        case .files: "folder"
        }
    }
}

/// A watch's page: what needs doing, three key figures, then the detail in four tabs.
struct WatchDetailView: View {
    let watch: Watch
    /// Set in the main window, where a wanted watch can be moved into the collection.
    var onAcquire: (() -> Void)?
    /// Set in the main window: selling, archiving and deleting act through it.
    var router: AppRouter?
    @Environment(\.openWindow) private var openWindow
    @State private var showsHistory = false
    @State private var showsSpecifications = false
    @Environment(\.modelContext) private var context
    #if DEBUG
    @State private var tab: WatchDetailTab = UISnapshot.detailTab ?? .overview
    #else
    @State private var tab: WatchDetailTab = .overview
    #endif
    @State private var isEditing = false
    @State private var isConfirmingSale = false
    @State private var actionSheet: AppSheet?
    @State private var isChoosingPhoto = false
    @State private var isConfirmingPhotoRemoval = false
    @State private var errorMessage: String?
    @Environment(\.services) private var services

    var body: some View {
        GeometryReader { proxy in
            if proxy.size.width >= 780 {
                // The lot page: the piece stays put on the left while the page scrolls beside it.
                HStack(alignment: .top, spacing: 0) {
                    VStack(spacing: Spacing.s) {
                        stage.frame(maxHeight: min(proxy.size.height - Theme.margin * 2, 680))
                    }
                    .frame(width: min(proxy.size.width * 0.4, 440))
                    .padding(.leading, Theme.margin)
                    .padding(.vertical, Theme.margin)
                    ScrollView {
                        page
                            .padding(Theme.margin)
                            .frame(maxWidth: 700, alignment: .leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: Spacing.xl) {
                        stage.frame(height: 300)
                        page
                    }
                    .padding(Spacing.xl)
                }
            }
        }
        .cabinetBackground()
        .toolbar {
            ToolbarItem {
                Button("Edit", systemImage: "pencil") { isEditing = true }
                    .help("Edit this watch")
            }
        }
        .sheet(isPresented: $isEditing) { WatchEditContent(watch: watch) }
        .confirmationDialog("Remove this photo?", isPresented: $isConfirmingPhotoRemoval, titleVisibility: .visible) {
            Button("Remove", role: .destructive) { removePrimaryPhoto() }
        } message: {
            Text("The stored copy is deleted. This can't be undone.")
        }
        .sheet(item: $actionSheet) { sheet in
            switch sheet {
            case .timing: TimingSyncSheet(watch: watch)
            case .recordValuation: RecordValuationSheet(watch: watch)
            case .serviceRecord: ServiceRecordSheet(watch: watch)
            case .reminder: ReminderSheet(watch: watch)
            case .wearLog: WearLogSheet(watch: watch)
            default: EmptyView()
            }
        }
        .alert("Couldn't Update Photo", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    /// A wanted watch has nothing to care for yet.
    private var tabs: [WatchDetailTab] {
        watch.ownershipStatus == .dream ? [.overview, .value, .files] : WatchDetailTab.allCases
    }

    // MARK: Page

    private var page: some View {
        VStack(alignment: .leading, spacing: Spacing.xl) {
            identity
            attentionLine
            metrics
            tabStrip
            tabContent
        }
    }

    private var stage: some View {
        WatchImageView(watch: watch, maxPixelSize: 1100, showsCatalogCredit: true)
            .clipShape(.rect(cornerRadius: Theme.plateRadius, style: .continuous))
            .overlay(alignment: .topTrailing) {
                Menu("Photo", systemImage: "photo") {
                    Button("Choose Photo…") { isChoosingPhoto = true }
                    if watch.primaryImageFileName != nil {
                        Button("Remove Photo…", role: .destructive) { isConfirmingPhotoRemoval = true }
                    }
                }
                .labelStyle(.iconOnly)
                .menuStyle(.button)
                .buttonStyle(.glass)
                .menuIndicator(.hidden)
                .fixedSize()
                .padding(Spacing.s)
                .help("Photo")
            }
            .photoImport(for: watch, isImporting: $isChoosingPhoto, makeFirstPrimary: true)
    }

    private var identity: some View {
        VStack(alignment: .leading, spacing: Spacing.s - 2) {
            Eyebrow(watch.brand)
            Text(watch.model)
                .font(.display(38))
                .lineLimit(3)
                .minimumScaleFactor(0.7)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if !factLine.isEmpty {
                Text(factLine)
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundStyle(Theme.ink3)
                    .textSelection(.enabled)
            }
            if watch.ownershipStatus != .owned {
                Label(watch.ownershipStatus.title, systemImage: watch.ownershipStatus == .dream ? "sparkles" : "archivebox")
                    .font(.callout)
                    .padding(.top, Spacing.xs)
            }
            headerActions.padding(.top, Spacing.m)
        }
    }

    /// The everyday actions, in sight instead of behind menus.
    private var headerActions: some View {
        HStack(spacing: Spacing.s) {
            switch watch.ownershipStatus {
            case .owned:
                WearTodayButton(watch: watch)
                    .buttonStyle(.cabinetPrimary)
                Button("Measure") { actionSheet = .timing(watch.id) }
                    .buttonStyle(.cabinet)
                Menu("Log…") {
                    Button("Add Service Record…") { actionSheet = .serviceRecord(watch.id) }
                    Button("Record Valuation…") { actionSheet = .recordValuation(watch.id) }
                    Button("Add Reminder…") { actionSheet = .reminder(watch.id) }
                    Button("Log Wear on Another Day…") { actionSheet = .wearLog(watch.id) }
                }
                .menuStyle(.button)
                .buttonStyle(.cabinet)
                .fixedSize()
            case .dream:
                if let onAcquire {
                    Button("Move to My Watches…", action: onAcquire).buttonStyle(.cabinetPrimary)
                }
            case .archived, .sold:
                if let router {
                    Button("Restore to Collection") { router.setArchived(false, ids: [watch.id]) }
                        .buttonStyle(.cabinetPrimary)
                }
            }
            moreMenu
        }
        .controlSize(.large)
    }

    /// Everything else one can do with this watch, so nothing depends on a right click.
    private var moreMenu: some View {
        Menu {
            Button("Edit…", systemImage: "pencil") { isEditing = true }
            Button("Open in New Window", systemImage: "macwindow.badge.plus") { openWindow(id: WindowID.watchDetail, value: watch.id) }
            if let router {
                Divider()
                if watch.ownershipStatus == .owned {
                    Button("Mark as Sold…", systemImage: "tag") { isConfirmingSale = true }
                    Button("Archive", systemImage: "archivebox") { router.setArchived(true, ids: [watch.id]) }
                }
                Button("Delete…", systemImage: "trash", role: .destructive) { router.requestDelete([watch.id]) }
            }
        } label: {
            Image(systemName: "ellipsis").accessibilityLabel("More Actions")
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(.cabinet)
        .fixedSize()
        .confirmationDialog("Mark this watch as sold?", isPresented: $isConfirmingSale, titleVisibility: .visible) {
            Button("Mark as Sold") { router?.markSold([watch.id]) }
        } message: {
            Text("It moves to Sold & Archived with its history. You can restore it at any time.")
        }
    }

    /// The one thing this watch needs most, with the button that does it.
    @ViewBuilder
    private var attentionLine: some View {
        if let item = AttentionService.items(for: [watch]).first, watch.ownershipStatus == .owned {
            let tint = item.kind == .serviceOverdue ? Theme.overdue : Theme.soon
            VStack(spacing: Spacing.s) {
                Hairline()
                HStack(spacing: Spacing.s) {
                    Circle().fill(tint).frame(width: 7, height: 7).accessibilityHidden(true)
                    Text(item.reason).font(.system(size: 13)).foregroundStyle(tint)
                    Spacer(minLength: Spacing.m)
                    Group {
                        switch item.kind {
                        case .timingInProgress, .timingChange:
                            Button("Measure") { actionSheet = .timing(watch.id) }
                        case .serviceOverdue, .serviceDue, .noServiceHistory:
                            Button("Log Service") { actionSheet = .serviceRecord(watch.id) }
                        case .staleValuation, .missingValuation:
                            Button("Add Value") { actionSheet = .recordValuation(watch.id) }
                        case .dreamTarget:
                            EmptyView()
                        }
                    }
                    .buttonStyle(.cabinetLink)
                }
                Hairline()
            }
        }
    }

    /// Chapters of the page.
    private var tabStrip: some View {
        VStack(spacing: 0) {
            HStack(spacing: Spacing.xl) {
                ForEach(tabs) { item in
                    Button { tab = item } label: {
                        Text(item.title)
                            .font(.system(size: 13, weight: tab == item ? .semibold : .regular))
                            .foregroundStyle(tab == item ? Theme.accent : Theme.ink2)
                            .padding(.bottom, Spacing.s)
                            .overlay(alignment: .bottom) {
                                if tab == item { Rectangle().fill(Theme.accent).frame(height: 2) }
                            }
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(tab == item ? .isSelected : [])
                }
                Spacer(minLength: 0)
            }
            Hairline()
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Section")
    }

    /// Reference, year and calibre on one line.
    private var factLine: String {
        [watch.reference.isEmpty ? nil : watch.reference, watch.nickname.map { "“\($0)”" },
         watch.productionYear.map { String($0) }, watch.movementName]
            .compactMap { $0 }
            .joined(separator: " · ")
    }

    // MARK: Metrics

    @ViewBuilder
    private var metrics: some View {
        if watch.ownershipStatus == .dream { dreamMetrics } else { ownedMetrics }
    }

    private var dreamMetrics: some View {
        let money = MoneyFormatter(currencyCode: watch.valuationCurrency)
        return LazyVGrid(columns: [GridItem(.adaptive(minimum: 170), alignment: .topLeading)], alignment: .leading, spacing: Spacing.l) {
            MetricView(title: loc("Estimated Market Value"), value: watch.currentEstimatedValue.map { money.string(from: $0) } ?? loc("Not set"), isSensitive: true)
            MetricView(
                title: loc("Change Since Added"),
                value: watch.dreamChangeSinceAdded.map { money.signedString(from: $0) } ?? "—",
                detail: watch.dreamChangeFraction.map { PercentageFormatter.signedString(fromFraction: $0) }, isSensitive: true)
            MetricView(title: loc("Target Price"), value: watch.dreamTarget.map { money.string(from: $0) } ?? loc("Not set"), isSensitive: true)
            MetricView(title: loc("Distance to Target"), value: watch.dreamTargetStatus.summary(currencyCode: watch.valuationCurrency), isSensitive: true)
        }
    }

    /// Three answers: what it's worth, how it runs, how much it's worn.
    private var ownedMetrics: some View {
        let money = MoneyFormatter(currencyCode: watch.valuationCurrency)
        let health = WatchHealthService.assess(watch).status
        let daysWorn = WearStatistics.daysWornThisYear(watch)
        return HStack(alignment: .top, spacing: Spacing.l) {
            keyFigure(loc("Value"),
                      value: watch.currentEstimatedValue.map { money.string(from: $0) } ?? loc("Not set"),
                      detail: watch.gainLoss.map { locf("%@ since purchase", money.signedString(from: $0)) },
                      isSensitive: true)
            keyFigure(loc("Accuracy"),
                      value: watch.latestTimingRate.map { TimingRateFormatter.string(secondsPerDay: $0) } ?? loc("No data"),
                      color: watch.latestTimingRate != nil && health == .attention ? Theme.soon : Theme.ink,
                      detail: watch.latestTimingRate == nil ? nil : health.title)
            keyFigure(loc("Worn This Year"),
                      value: plural(daysWorn, "%lld day", "%lld days"),
                      detail: watch.lastWornDate.map { locf("Last: %@", RelativeDateFormatter.string(from: $0)) } ?? loc("Never logged"))
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.top, Spacing.m)
        .overlay(alignment: .top) { Rectangle().fill(Theme.ink).frame(height: 1).accessibilityHidden(true) }
    }

    private func keyFigure(_ title: String, value: String, color: Color = .primary, detail: String?, isSensitive: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(title).font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1)
            Text(value)
                .font(.figure(32))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .modifier(ConditionalSensitive(isOn: isSensitive))
            if let detail {
                Text(detail).font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(2)
                    .modifier(ConditionalSensitive(isOn: isSensitive))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .accessibilityElement(children: .combine)
    }

    // MARK: Tabs

    @ViewBuilder
    private var tabContent: some View {
        switch tab {
        case .overview:
            VStack(alignment: .leading, spacing: Spacing.xl) {
                quickSpecs
                // What matters about a wanted watch: its price against the one you would pay.
                if watch.ownershipStatus == .dream { dreamChart }
                WatchOverviewTab(watch: watch)
            }
        case .value: WatchValueTab(watch: watch)
        case .care: careContent
        case .files: filesContent
        }
    }

    private var dreamChart: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Text("Price Against Your Target").font(.system(size: 13, weight: .semibold)).accessibilityAddTraits(.isHeader)
            ValueChart(points: ValueHistory.points(for: watch), currencyCode: watch.valuationCurrency,
                       reference: watch.dreamTarget.map { (NSDecimalNumber(decimal: $0).doubleValue, loc("Target")) })
                .sensitive()
        }
    }

    /// The facts a collector quotes, without opening the full passport in Files.
    @ViewBuilder
    private var quickSpecs: some View {
        let candidates: [(String, String?)] = [
            (loc("Case Diameter"), watch.caseDiameter.map { "\($0.formatted(.number.precision(.fractionLength(0...1)))) mm" }),
            (loc("Case Material"), watch.caseMaterial),
            (loc("Dial"), watch.dialDescription),
            (loc("Bracelet or Strap"), watch.braceletOrStrap),
            (loc("Water Resistance"), watch.waterResistance.map { "\($0) m" }),
            (loc("Power Reserve"), watch.powerReserve.map { "\($0) h" }),
        ]
        let facts = candidates.compactMap { title, value in value.flatMap { $0.isEmpty ? nil : (title, $0) } }
        if !facts.isEmpty {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 230), spacing: Spacing.xl, alignment: .top)],
                      alignment: .leading, spacing: 0) {
                ForEach(facts, id: \.0) { title, value in
                    VStack(spacing: 0) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(title).foregroundStyle(.secondary)
                            Spacer(minLength: Spacing.m)
                            Text(value).multilineTextAlignment(.trailing).lineLimit(2).textSelection(.enabled)
                        }
                        .font(.system(size: 13))
                        .padding(.vertical, 7)
                        .accessibilityElement(children: .combine)
                        Hairline()
                    }
                }
            }
        }
    }

    /// Every reason behind the banner, then accuracy, then service and reminders.
    private var careContent: some View {
        let reasons = MaintenanceOverview.summary(for: watch).reasons
        return VStack(alignment: .leading, spacing: Spacing.xxl) {
            if reasons.count > 1 {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    ForEach(reasons, id: \.self) { Label($0, systemImage: "info.circle") }
                }
                .foregroundStyle(.secondary)
            }
            WatchTimingTab(watch: watch)
            WatchServiceTab(watch: watch)
        }
    }

    private var filesContent: some View {
        VStack(alignment: .leading, spacing: Spacing.xxl) {
            if watch.ownershipStatus != .dream { WatchDocumentsTab(watch: watch) }
            WatchPhotosTab(watch: watch)
            DisclosureGroup("Specifications", isExpanded: $showsSpecifications) {
                WatchDetailsTab(watch: watch).font(.body).padding(.top, Spacing.m)
            }
            .font(.headline)
            DisclosureGroup("Full History", isExpanded: $showsHistory) {
                WatchHistoryTab(watch: watch).font(.body).padding(.top, Spacing.m)
            }
            .font(.headline)
        }
    }

    private func removePrimaryPhoto() {
        do {
            try WatchPhotoService.removePrimary(for: watch, storage: services.imageStorage, context: context)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
