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
