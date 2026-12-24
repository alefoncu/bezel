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
    @State private var showsHistory = false
    @State private var showsSpecifications = false
    @Environment(\.modelContext) private var context
    #if DEBUG
    @State private var tab: WatchDetailTab = UISnapshot.detailTab ?? .overview
    #else
    @State private var tab: WatchDetailTab = .overview
    #endif
    @State private var isEditing = false
    @State private var actionSheet: AppSheet?
    @State private var isChoosingPhoto = false
    @State private var isConfirmingPhotoRemoval = false
    @State private var errorMessage: String?
    @Environment(\.services) private var services

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.xl) {
                header
                Picker("Section", selection: $tab) {
                    ForEach(tabs) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
                .controlSize(.large)
                tabContent
            }
            .padding(Spacing.xl)
            .frame(maxWidth: 1100, alignment: .leading)
            .frame(maxWidth: .infinity)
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

    // MARK: Header

    /// The watch large on its stage, with its name, actions and three figures beside it.
    private var header: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: Spacing.xl + 2) {
                stage(width: 330, height: 390)
                summaryColumn.frame(minWidth: 380)
            }
            VStack(alignment: .leading, spacing: Spacing.l) {
                HStack(alignment: .top, spacing: Spacing.l) {
                    stage(width: 180, height: 210)
                    identity
                }
                attentionBanner
                metrics
            }
        }
    }

    private func stage(width: CGFloat, height: CGFloat) -> some View {
        WatchImageView(watch: watch, maxPixelSize: 900, showsCatalogCredit: true)
            .frame(width: width, height: height)
            .clipShape(.rect(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Theme.hairline))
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
                .padding(Spacing.m - 2)
                .help("Photo")
            }
            .photoImport(for: watch, isImporting: $isChoosingPhoto, makeFirstPrimary: true)
    }

    private var summaryColumn: some View {
        VStack(alignment: .leading, spacing: Spacing.l) {
            identity
            attentionBanner
            metrics
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var identity: some View {
        VStack(alignment: .leading, spacing: Spacing.s - 2) {
            Eyebrow(watch.brand)
            Text(watch.model)
                .font(.display(34))
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if !factLine.isEmpty {
                Text(factLine)
                    .font(.system(size: 12.5, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
            if watch.ownershipStatus != .owned {
                Label(watch.ownershipStatus.title, systemImage: watch.ownershipStatus == .dream ? "sparkles" : "archivebox")
                    .font(.callout)
                    .padding(.top, Spacing.xs)
            }
            if watch.ownershipStatus == .owned {
                headerActions.padding(.top, Spacing.s)
            }
            if watch.ownershipStatus == .dream, let onAcquire {
                Button("Move to My Watches…", systemImage: "arrow.right.circle", action: onAcquire)
                    .buttonStyle(.cabinetPrimary)
                    .controlSize(.large)
                    .padding(.top, Spacing.s)
            }
        }
    }

    /// The everyday actions, in sight instead of behind menus.
    private var headerActions: some View {
        HStack(spacing: Spacing.s) {
            WearTodayButton(watch: watch)
                .buttonStyle(.cabinetPrimary)
            Button("Measure", systemImage: "scope") { actionSheet = .timing(watch.id) }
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
        }
        .controlSize(.large)
    }

    /// The one thing this watch needs most, with the button that does it.
    @ViewBuilder
    private var attentionBanner: some View {
        if let item = AttentionService.items(for: [watch]).first, watch.ownershipStatus == .owned {
            let tint = item.kind == .serviceOverdue ? Theme.overdue : Theme.soon
            HStack(spacing: Spacing.m) {
                Image(systemName: "exclamationmark.circle.fill")
                    .foregroundStyle(tint)
                    .accessibilityHidden(true)
                Text(item.reason).font(.system(size: 13.5, weight: .semibold))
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
                .buttonStyle(.cabinet)
            }
            .padding(.horizontal, Spacing.l)
            .padding(.vertical, Spacing.m)
            .background(tint.opacity(0.12), in: .rect(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(tint.opacity(0.4)))
        }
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
        return HStack(alignment: .top, spacing: Spacing.m) {
            keyFigure(loc("Value"),
                      value: watch.currentEstimatedValue.map { money.string(from: $0) } ?? loc("Not set"),
                      detail: watch.gainLoss.map { locf("%@ since purchase", money.signedString(from: $0)) },
                      isSensitive: true)
            keyFigure(loc("Accuracy"),
                      value: watch.latestTimingRate == nil ? loc("No data") : health.title,
                      color: watch.latestTimingRate == nil ? .primary : health == .attention ? Theme.soon : health == .unknown ? .primary : Theme.good,
                      detail: watch.latestTimingRate.map { TimingRateFormatter.string(secondsPerDay: $0) })
            keyFigure(loc("Worn This Year"),
                      value: plural(daysWorn, "%lld day", "%lld days"),
                      detail: watch.lastWornDate.map { locf("Last: %@", RelativeDateFormatter.string(from: $0)) } ?? loc("Never logged"))
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func keyFigure(_ title: String, value: String, color: Color = .primary, detail: String?, isSensitive: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(title).font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1)
            Text(value)
                .font(.figure(27))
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
        .cabinetCard(padding: Spacing.m + 2, radius: 16)
        .accessibilityElement(children: .combine)
    }

    // MARK: Tabs

    @ViewBuilder
    private var tabContent: some View {
        switch tab {
        case .overview:
            VStack(alignment: .leading, spacing: Spacing.xl) {
                quickSpecs
                WatchOverviewTab(watch: watch)
            }
        case .value: WatchValueTab(watch: watch).sensitive()
        case .care: careContent
        case .files: filesContent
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
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 190), spacing: Spacing.l, alignment: .topLeading)],
                      alignment: .leading, spacing: Spacing.l) {
                ForEach(facts, id: \.0) { title, value in
                    VStack(alignment: .leading, spacing: 3) {
                        Eyebrow(title)
                        Text(value).font(.system(size: 13.5)).lineLimit(2).textSelection(.enabled)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .cabinetCard()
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
