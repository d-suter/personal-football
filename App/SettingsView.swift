import SwiftUI

/// Keys for the choices saved on this device.
enum Setting {
    static let premier = "showPremierLeague"
    static let champions = "showChampionsLeague"
    static let appearance = "appearance"
    static let fullTables = "fullTables"
    static let news = "showNews"
    static let startWithNow = "startWithNow"
}

enum Appearance: String, CaseIterable, Identifiable {
    case system, light, dark

    var id: Self { self }
    var name: String { rawValue.capitalized }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

struct SettingsView: View {
    @AppStorage(Setting.premier) private var premier = true
    @AppStorage(Setting.champions) private var champions = true
    @AppStorage(Setting.appearance) private var appearance = Appearance.system
    @AppStorage(Setting.fullTables) private var fullTables = false
    @AppStorage(Setting.news) private var news = true
    @AppStorage(Setting.startWithNow) private var startWithNow = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Appearance") {
                    Picker("Appearance", selection: $appearance) {
                        ForEach(Appearance.allCases) { Text($0.name).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }
                Section {
                    // The last one stays on, or the app would have nothing to show.
                    Toggle("Premier League", isOn: $premier).disabled(premier && !champions)
                    Toggle("Champions League", isOn: $champions).disabled(champions && !premier)
                } header: {
                    Text("Competitions")
                } footer: {
                    Text("Turning one off hides its tab and its matches.")
                }
                Section("League pages") {
                    Toggle("Always show full tables", isOn: $fullTables)
                    Toggle("News", isOn: $news)
                }
                Section {
                    Toggle("Start with Now on", isOn: $startWithNow)
                } header: {
                    Text("Matches")
                } footer: {
                    Text("Opens the app on live matches.")
                }
                Section {
                    LabeledContent("Version", value: version)
                }
            }
            // The app's own tint is black or white, which would hide the switch.
            .tint(.green)
            .navigationTitle("Settings")
            .collapsingTitle()
        }
    }

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "–"
    }
}
