import SwiftData
import SwiftUI

enum WatchDetailTab: String, CaseIterable, Identifiable {
    case overview, value, timing, service, documents, history, photos, details

    var id: String { rawValue }
    var title: String { loc(rawValue.titleCasedFromCamelCase) }

    var systemImage: String {
        switch self {
        case .overview: "clock"
        case .value: "chart.line.uptrend.xyaxis"
        case .timing: "gauge.with.needle"
        case .service: "wrench.and.screwdriver"
        case .documents: "doc.text"
        case .history: "clock.arrow.circlepath"
        case .photos: "photo"
        case .details: "info.circle"
        }
    }
}

/// A watch's digital passport. Timing, Service and Documents tabs arrive with their features.
struct WatchDetailView: View {
    let watch: Watch
    @Environment(\.modelContext) private var context
    @State private var tab: WatchDetailTab = .overview
    @State private var isEditing = false
    @State private var touchBarSheet: AppSheet?
    @State private var isChoosingPhoto = false
    @State private var errorMessage: String?
    @Environment(\.services) private var services

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.xl) {
                header
                metrics
                Picker("Section", selection: $tab) {
                    ForEach(tabs) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                tabContent
            }
            .padding(Spacing.xl)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .toolbar {
            ToolbarItem {
                Button("Edit", systemImage: "pencil") { isEditing = true }
                    .help("Edit this watch")
            }
        }
        .sheet(isPresented: $isEditing) { WatchEditContent(watch: watch) }
        .nativeTouchBar(touchBarLayout)
        .sheet(item: $touchBarSheet) { sheet in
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

    /// A dream watch has no timing, service or documents of its own yet.
    private var tabs: [WatchDetailTab] {
        watch.ownershipStatus == .dream ? [.overview, .value, .history, .photos, .details] : WatchDetailTab.allCases
    }

    private var touchBarLayout: TouchBarLayout {
        let common: [WatchDetailTab] = watch.ownershipStatus == .dream ? [.overview, .value] : [.overview, .value, .timing]
        let other = tabs.filter { !common.contains($0) }
        var controls = [
            TouchBarControl(id: "tabs", title: loc("Section"), kind: .segments(
                labels: common.map(\.title), symbols: nil,
                selected: common.firstIndex(of: tab) ?? -1, select: { tab = common[$0] })),
            TouchBarControl(id: "moreTabs", title: common.contains(tab) ? loc("More Sections") : tab.title,
                kind: .popover(symbol: common.contains(tab) ? "ellipsis" : tab.systemImage, controls: [
                    TouchBarControl(id: "sections", title: loc("Section"), kind: .scrubber(
                        labels: other.map(\.title),
                        selected: other.firstIndex(of: tab) ?? -1, select: { tab = other[$0] })),
                ])),
            TouchBarControl.button("edit", loc("Edit"), symbol: "pencil", imageOnly: true) { isEditing = true },
            TouchBarControl.button("valuation", loc("Record Valuation…"), symbol: "chart.line.uptrend.xyaxis") {
                touchBarSheet = .recordValuation(watch.id)
            },
            TouchBarControl.button("photo", loc("Choose Photo…"), symbol: "photo") { isChoosingPhoto = true },
        ]
        if watch.ownershipStatus != .dream {
            controls.append(.button("measure", loc("Measure"), symbol: "scope", prominent: true) {
                touchBarSheet = .timing(watch.id)
            })
            controls.append(.button("service", loc("Add Service Record…"), symbol: "wrench.and.screwdriver") {
                touchBarSheet = .serviceRecord(watch.id)
            })
            controls.append(.button("reminder", loc("Add Reminder…"), symbol: "bell.badge") {
                touchBarSheet = .reminder(watch.id)
            })
            controls.append(.button("wear", loc("Log Wear on Another Day…"), symbol: "calendar.badge.plus") {
                touchBarSheet = .wearLog(watch.id)
            })
        }
        let primary: String
        switch tab {
        case .value: primary = "valuation"
        case .photos: primary = "photo"
        case .service: primary = "service"
        default: primary = watch.ownershipStatus == .dream ? "valuation" : "measure"
        }
        if let action = controls.first(where: { $0.id == primary }) {
            controls.append(TouchBarControl(id: "primary", title: action.title, kind: action.kind))
        }
        return TouchBarLayout(id: watch.ownershipStatus == .dream ? "detail.dream" : "detail.watch",
                              controls: controls,
                              defaults: ["tabs", "moreTabs", TouchBarLayout.space, "primary", "edit"],
                              principal: "tabs", enabled: !isEditing && !isChoosingPhoto &&
                              touchBarSheet == nil && errorMessage == nil)
    }

    // MARK: Header

    private var header: some View {
        HStack(alignment: .top, spacing: Spacing.xl) {
            VStack(spacing: Spacing.s) {
                WatchImageView(fileName: watch.primaryImageFileName, maxPixelSize: 720, identity: watch.marketIdentity, showsCatalogCredit: true)
                    .frame(width: 200, height: 200)
                    .clipShape(.rect(cornerRadius: 12))
                    .photoImport(for: watch, isImporting: $isChoosingPhoto, makeFirstPrimary: true)
                Menu("Photo", systemImage: "photo") {
                    Button("Choose Photo…") { isChoosingPhoto = true }
                    if watch.primaryImageFileName != nil {
                        Button("Remove Photo", role: .destructive) { removePrimaryPhoto() }
                    }
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
            }

            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text(watch.brand.uppercased())
                    .font(.callout.weight(.medium))
                    .foregroundStyle(.secondary)
                Text(watch.model)
                    .font(.largeTitle.weight(.semibold))
                    .lineLimit(3)
                if !watch.reference.isEmpty {
                    Text(watch.reference)
                        .font(.title3.monospaced())
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }
                if let subtitle {
                    Text(subtitle).foregroundStyle(.secondary)
                }
                if watch.ownershipStatus != .owned {
                    Label(watch.ownershipStatus.title, systemImage: watch.ownershipStatus == .dream ? "sparkles" : "archivebox")
                        .font(.callout)
                        .padding(.top, Spacing.xs)
                }
            }
            Spacer(minLength: 0)
        }
    }

    private var subtitle: String? {
        let parts = [watch.nickname.map { "“\($0)”" }, watch.productionYear.map { String($0) }, watch.movementName]
            .compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    // MARK: Metrics

    @ViewBuilder
    private var metrics: some View {
        if watch.ownershipStatus == .dream { dreamMetrics } else { ownedMetrics }
    }

    private var dreamMetrics: some View {
        let money = MoneyFormatter(currencyCode: watch.valuationCurrency)
        return LazyVGrid(columns: [GridItem(.adaptive(minimum: 160), alignment: .topLeading)], alignment: .leading, spacing: Spacing.l) {
            MetricView(title: loc("Estimated Market Value"), value: watch.currentEstimatedValue.map { money.string(from: $0) } ?? loc("Not set"), isSensitive: true)
            MetricView(
                title: loc("Change Since Added"),
                value: watch.dreamChangeSinceAdded.map { money.signedString(from: $0) } ?? "—",
                detail: watch.dreamChangeFraction.map { PercentageFormatter.signedString(fromFraction: $0) }, isSensitive: true)
            MetricView(title: loc("Target Price"), value: watch.dreamTarget.map { money.string(from: $0) } ?? loc("Not set"), isSensitive: true)
            MetricView(title: loc("Distance to Target"), value: watch.dreamTargetStatus.summary(currencyCode: watch.valuationCurrency), isSensitive: true)
            MetricView(title: loc("Priority"), value: watch.dreamMetadata?.priority.title ?? "—")
        }
    }

    private var ownedMetrics: some View {
        let money = MoneyFormatter(currencyCode: watch.valuationCurrency)
        return LazyVGrid(columns: [GridItem(.adaptive(minimum: 160), alignment: .topLeading)], alignment: .leading, spacing: Spacing.l) {
            MetricView(
                title: loc("Estimated Market Value"),
                value: watch.currentEstimatedValue.map { money.string(from: $0) } ?? loc("Not set"), isSensitive: true)
            MetricView(
                title: loc("Gain/Loss"),
                value: watch.gainLoss.map { money.signedString(from: $0) } ?? "—",
                detail: watch.gainFraction.map { PercentageFormatter.signedString(fromFraction: $0) }, isSensitive: true)
            MetricView(
                title: loc("Latest Timing"),
                value: watch.latestTimingRate.map { TimingRateFormatter.string(secondsPerDay: $0) } ?? loc("No data")
            )
            MetricView(
                title: loc("Timing Health"),
                value: WatchHealthService.assess(watch).status.title
            )
            MetricView(
                title: loc("Last Service"),
                value: watch.lastServiceDate.map { RelativeDateFormatter.string(from: $0) } ?? loc("None recorded")
            )
            MetricView(
                title: loc("Next Reminder"),
                value: watch.nextDueTask?.dueDate.map { RelativeDateFormatter.string(from: $0) } ?? loc("None"),
                detail: watch.nextDueTask?.title
            )
            MetricView(
                title: loc("Last Worn"),
                value: watch.lastWornDate.map { RelativeDateFormatter.string(from: $0) } ?? loc("Never logged")
            )
        }
    }

    // MARK: Tabs

    @ViewBuilder
    private var tabContent: some View {
        switch tab {
        case .overview: WatchOverviewTab(watch: watch)
        case .value: WatchValueTab(watch: watch).sensitive()
        case .timing: WatchTimingTab(watch: watch)
        case .service: WatchServiceTab(watch: watch)
        case .documents: WatchDocumentsTab(watch: watch)
        case .history: WatchHistoryTab(watch: watch)
        case .photos: WatchPhotosTab(watch: watch)
        case .details: WatchDetailsTab(watch: watch)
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
