import SwiftData
import SwiftUI

/// Native Settings window. Only sections with working controls are present;
/// Timing, Market Data, Notifications and Data & Backup arrive with their features.
struct SettingsView: View {
    var body: some View {
        TabView {
            Tab("General", systemImage: "gearshape") { GeneralSettingsView() }
            Tab("Appearance", systemImage: "circle.lefthalf.filled") { AppearanceSettingsView() }
            Tab("Timing", systemImage: "gauge.with.needle") { TimingSettingsView() }
            Tab("Notifications", systemImage: "bell") { NotificationsSettingsView() }
            Tab("Data & Backup", systemImage: "externaldrive") { DataBackupSettingsView() }
            Tab("Market Data", systemImage: "chart.line.uptrend.xyaxis") { MarketDataSettingsView() }
            Tab("Privacy", systemImage: "hand.raised") { PrivacySettingsView() }
        }
        .scenePadding()
        .frame(width: 640)
        .appAppearance()
    }
}

private struct GeneralSettingsView: View {
    @AppStorage(SettingsKey.startupSection) private var startupSection: AppSection = .overview
    @AppStorage(SettingsKey.preferredCurrency) private var currency = CurrencyPreference.defaultCode
    @AppStorage(SettingsKey.showMenuBarItem) private var showMenuBarItem = true

    var body: some View {
        Form {
            Picker("Preferred currency", selection: $currency) {
                ForEach(CurrencyPreference.allCodes, id: \.self) { Text("\($0) — \(CurrencyPreference.name(for: $0))").tag($0) }
            }
            Picker("Open at launch", selection: $startupSection) {
                ForEach(AppSection.allCases) { Text($0.title).tag($0) }
            }
            Toggle("Show Bezel in the menu bar", isOn: $showMenuBarItem)
        }
        .formStyle(.grouped)
    }
}

private struct AppearanceSettingsView: View {
    @AppStorage(SettingsKey.appearance) private var appearance: AppearancePreference = .system
    @AppStorage(SettingsKey.reduceAnimations) private var reduceAnimations = false

    var body: some View {
        Form {
            Picker("Appearance", selection: $appearance) {
                ForEach(AppearancePreference.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.inline)
            Section {
                Toggle("Reduce animations and haptics", isOn: $reduceAnimations)
            } footer: {
                Text("Bezel already follows the system Reduce Motion setting. This switch also turns off the drifting backdrop and trackpad haptics.")
            }
        }
        .formStyle(.grouped)
    }
}

private struct TimingSettingsView: View {
    @AppStorage(SettingsKey.defaultTimingPosition) private var position: TimingPosition = .onWrist

    var body: some View {
        Form {
            Picker("Default position", selection: $position) {
                ForEach(TimingPosition.allCases.filter { $0 != .unknown }, id: \.self) { Text($0.title).tag($0) }
            }
            Section {
                Text("Timing is measured by you pressing SYNC when the second hand reaches 12, which is accurate to about a quarter of a second. Rates are estimates from your own measurements, not a replacement for a watchmaker's equipment.")
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

private struct NotificationsSettingsView: View {
    @AppStorage(SettingsKey.remindersEnabled) private var enabled = true
    @AppStorage(SettingsKey.reminderLeadDays) private var leadDays = 14
    @AppStorage(SettingsKey.priceAlertsEnabled) private var priceAlerts = true
    @Environment(\.services) private var services
    @Environment(\.modelContext) private var context
    @State private var authorization: NotificationAuthorization?

    var body: some View {
        Form {
            Section {
                Toggle("Service reminders", isOn: $enabled)
                Picker("Notify me", selection: $leadDays) {
                    ForEach(ReminderPreferences.leadDayChoices, id: \.self) { days in
                        Text(days == 0 ? "On the due date" : "\(days) \(days == 1 ? "day" : "days") before").tag(days)
                    }
                }
                .disabled(!enabled)
            } footer: {
                Text("Reminders are local to this Mac. Nothing is sent to any server.")
            }

            Section {
                Toggle("Dream watch price alerts", isOn: $priceAlerts)
            } footer: {
                Text("Alerts are checked each time you record a new value for a dream watch. This app doesn't watch the market by itself: no market-data service is connected.")
            }

            Section("Permission") {
                switch authorization {
                case .authorized:
                    Label("Notifications are allowed.", systemImage: "checkmark.circle")
                case .notDetermined:
                    Text("You'll be asked for permission when you add your first reminder.").foregroundStyle(.secondary)
                    Button("Allow Notifications") { Task { await requestPermission() } }
                case .denied:
                    Label("Notifications are off for this app.", systemImage: "bell.slash")
                    Text("Reminders are still saved and shown in the app. To be alerted, allow notifications in System Settings.")
                        .foregroundStyle(.secondary)
                    Button("Open System Settings") { openSystemSettings() }
                case nil:
                    ProgressView().controlSize(.small)
                }
            }
        }
        .formStyle(.grouped)
        .task { authorization = await services.notifications.authorizationState() }
        .onChange(of: enabled) { resync() }
        .onChange(of: leadDays) { resync() }
    }

    private func resync() {
        Task { await ReminderService.syncAll(in: context, scheduler: services.notifications) }
    }

    private func requestPermission() async {
        _ = try? await services.notifications.requestAuthorization()
        authorization = await services.notifications.authorizationState()
        resync()
    }

    private func openSystemSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension") {
            NSWorkspace.shared.open(url)
        }
    }
}

private struct DataBackupSettingsView: View {
    @Query private var watches: [Watch]
    @State private var file: ExportFile?
    @State private var isExporting = false
    @State private var message: String?
    @State private var errorMessage: String?

    private var dataFolder: URL {
        URL.applicationSupportDirectory.appending(path: "Chronocomparador", directoryHint: .isDirectory)
    }

    var body: some View {
        Form {
            Section {
                Button("Export Full Backup…") {
                    do {
                        file = try BackupExport.file(for: watches)
                        isExporting = true
                    } catch {
                        errorMessage = error.localizedDescription
                    }
                }
                .disabled(watches.isEmpty)
                if let message { Label(message, systemImage: "checkmark.circle").foregroundStyle(.secondary) }
            } header: {
                Text("Backup")
            } footer: {
                Text("A readable JSON copy of everything. Spreadsheet exports are in Reports.")
            }

            EncryptedBackupSection(watches: watches)

            Section {
                Button("Show Data Folder in Finder") {
                    try? FileManager.default.createDirectory(at: dataFolder, withIntermediateDirectories: true)
                    NSWorkspace.shared.open(dataFolder)
                }
            } header: {
                Text("Where your data lives")
            } footer: {
                Text("Your collection, photos and documents are stored only on this Mac. Nothing is sent to any server, and cloud sync isn't enabled.")
            }
        }
        .formStyle(.grouped)
        .fileExporter(isPresented: $isExporting, document: file, contentType: .json, defaultFilename: BackupExport.defaultName()) { result in
            switch result {
            case .success(let url): message = "Saved “\(url.lastPathComponent)”."
            case .failure(let error): errorMessage = error.localizedDescription
            }
        }
        .alert("Couldn't Export", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }
}

private struct MarketDataSettingsView: View {
    @Environment(\.services) private var services
    @AppStorage(SettingsKey.automaticMarketRefresh) private var automaticRefresh = true

    var body: some View {
        Form {
            Section {
                LabeledContent("Provider", value: services.marketData.displayName)
                Toggle("Refresh market prices automatically", isOn: $automaticRefresh)
                Text("Bezel checks Dials when the collection opens and every 15 minutes while the app is open. Prices are medians of current listings, where available.")
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

private struct PrivacySettingsView: View {
    @AppStorage(SettingsKey.hideValues) private var hideValues = false
    @AppStorage(SettingsKey.spotlightEnabled) private var spotlightEnabled = true

    var body: some View {
        Form {
            Section {
                Toggle("Hide values", isOn: $hideValues)
                Toggle("Show watches in Spotlight", isOn: $spotlightEnabled)
            } footer: {
                Text("Blurs prices and estimated values across the app, handy for screen sharing (also View ▸ Hide Values, ⇧⌘H). Spotlight shows only brand, model and reference, never prices.")
            }
            Section {
                Text("Purchase prices, serial numbers and documents are stored on this Mac. Bezel looks up public reference numbers and currency codes on Dials for catalog photos and asking prices.")
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}
