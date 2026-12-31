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
    @AppStorage("selectedTab") private var tab = "matches"

    var body: some View {
        TabView(selection: $tab) {
            // Icons only; the names are still there for VoiceOver.
            Tab(value: "matches") {
                MatchesView()
            } label: {
                Image(systemName: "calendar").accessibilityLabel("Matches")
            }
            Tab(value: "premier") {
                LeagueView(league: .premier)
            } label: {
                Image("PremierLeague").accessibilityLabel("Premier League")
            }
            Tab(value: "champions") {
                LeagueView(league: .champions)
            } label: {
                Image("ChampionsLeague").accessibilityLabel("Champions League")
            }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
    }
}

extension View {
    /// Shows the title large in the top left, then small in the top middle once the list scrolls.
    func collapsingTitle() -> some View { modifier(CollapsingTitle()) }
}

private struct CollapsingTitle: ViewModifier {
    @State private var scrolled = false

    func body(content: Content) -> some View {
        content
            .onScrollGeometryChange(for: Bool.self) {
                $0.contentOffset.y + $0.contentInsets.top > 16
            } action: { _, isScrolled in
                withAnimation(.snappy) { scrolled = isScrolled }
            }
            .toolbarTitleDisplayMode(scrolled ? .inline : .inlineLarge)
    }
}
