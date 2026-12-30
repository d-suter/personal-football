import SwiftUI

@main
struct FootballApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
                .tint(.primary)
        }
    }
}

struct RootView: View {
    @AppStorage("tab") private var tab = "matches"

    var body: some View {
        TabView(selection: $tab) {
            Tab("Matches", systemImage: "calendar", value: "matches") { MatchesView() }
            Tab("Live", systemImage: "dot.radiowaves.left.and.right", value: "live") { LiveView() }
            Tab("Tables", systemImage: "list.number", value: "tables") { TablesView() }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
    }
}
