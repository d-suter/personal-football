import SwiftUI

struct MatchesView: View {
    @State private var day = Calendar.current.startOfDay(for: .now)

    var body: some View {
        NavigationStack {
            MatchList(
                key: day,
                empty: ContentUnavailableView(
                    "No matches", systemImage: "calendar",
                    description: Text("Nothing scheduled on this day."))
            ) {
                try await API.matches(on: day)
            }
            .navigationTitle(title)
            // A large title would sit under the day strip and get blurred by it.
            .toolbarTitleDisplayMode(.inlineLarge)
            .safeAreaBar(edge: .top) { DayStrip(day: $day) }
        }
    }

    private var title: String {
        let calendar = Calendar.current
        if calendar.isDateInToday(day) { return "Today" }
        if calendar.isDateInTomorrow(day) { return "Tomorrow" }
        if calendar.isDateInYesterday(day) { return "Yesterday" }
        return day.formatted(.dateTime.weekday(.wide).day().month())
    }
}

struct LiveView: View {
    var body: some View {
        NavigationStack {
            MatchList(
                key: "live",
                empty: ContentUnavailableView(
                    "Nothing live", systemImage: "moon.zzz",
                    description: Text("Matches appear here once they kick off."))
            ) {
                try await API.liveMatches()
            }
            .navigationTitle("Live")
        }
    }
}

/// Loads matches, keeps them fresh while on screen, and lists them by competition.
struct MatchList<Key: Hashable>: View {
    let key: Key
    let empty: ContentUnavailableView<Label<Text, Image>, Text?, EmptyView>
    let load: () async throws -> [LeagueMatches]

    @State private var groups: [LeagueMatches]?
    @State private var failed = false

    var body: some View {
        List {
            ForEach(groups ?? []) { group in
                Section {
                    ForEach(group.matches) { match in
                        NavigationLink(value: match) { MatchRow(match: match) }
                    }
                } header: {
                    Text(group.league.name)
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(Color(.secondaryLabel))
                }
                .listSectionSeparator(.hidden)
            }
        }
        .listStyle(.plain)
        .navigationLinkIndicatorVisibility(.hidden)
        .overlay {
            if failed, groups == nil {
                LoadFailedView { await refresh() }
            } else if let groups, groups.isEmpty {
                empty
            } else if groups == nil {
                ProgressView()
            }
        }
        .navigationDestination(for: Match.self) { MatchView(match: $0) }
        .refreshable { await refresh() }
        .task(id: key) {
            groups = nil
            failed = false
            while !Task.isCancelled {
                await refresh()
                try? await Task.sleep(for: .seconds(hasLive ? 30 : 120))
            }
        }
    }

    private var hasLive: Bool {
        groups?.contains { $0.matches.contains { $0.status.isLive } } ?? false
    }

    private func refresh() async {
        do {
            let result = try await load()
            guard !Task.isCancelled else { return }
            groups = result
            failed = false
        } catch {
            // Keep showing the last good data; only the empty screen reports an error.
            if !Task.isCancelled { failed = true }
        }
    }
}

struct MatchRow: View {
    let match: Match

    var body: some View {
        HStack(spacing: 16) {
            StatusLabel(match: match)
                .font(.footnote)
                .frame(minWidth: 52, alignment: .leading)
            VStack(alignment: .leading, spacing: 6) {
                side(match.home)
                side(match.away)
            }
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
    }

    private func side(_ side: Match.Side) -> some View {
        HStack(spacing: 10) {
            Crest(teamID: side.teamID)
            Text(side.name)
            Spacer()
            if let score = side.score {
                Text(score).fontWeight(.semibold).monospacedDigit()
            }
        }
    }
}

/// Kick-off time, live minute, or final status.
struct StatusLabel: View {
    let match: Match
    var status: Status?

    var body: some View {
        let status = status ?? match.status
        if status.isUpcoming {
            Text(match.date, format: .dateTime.hour().minute()).foregroundStyle(.secondary)
        } else {
            Text(status.label)
                .foregroundStyle(status.isLive ? AnyShapeStyle(.red) : AnyShapeStyle(.secondary))
                .monospacedDigit()
        }
    }
}

struct LoadFailedView: View {
    let retry: () async -> Void

    var body: some View {
        ContentUnavailableView {
            Label("Couldn’t load", systemImage: "wifi.slash")
        } description: {
            Text("Check your connection and try again.")
        } actions: {
            Button("Try Again") { Task { await retry() } }
                .buttonStyle(.glass)
        }
    }
}

/// A week back and two weeks ahead, with a glass pill on the selected day.
struct DayStrip: View {
    @Binding var day: Date
    @Namespace private var glass

    private var days: [Date] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        return (-7...14).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                GlassEffectContainer {
                    HStack(spacing: 4) {
                        ForEach(days, id: \.self) { date in
                            Button {
                                withAnimation(.snappy) {
                                    day = date
                                    proxy.scrollTo(date, anchor: .center)
                                }
                            } label: {
                                cell(date)
                            }
                            .buttonStyle(.plain)
                            .id(date)
                        }
                    }
                    .padding(.horizontal)
                    .padding(.vertical, 6)
                }
            }
            .scrollIndicators(.hidden)
            .onAppear { proxy.scrollTo(day, anchor: .center) }
        }
    }

    @ViewBuilder private func cell(_ date: Date) -> some View {
        let selected = date == day
        let label = VStack(spacing: 2) {
            Text(date, format: .dateTime.weekday(.abbreviated)).font(.caption2)
            Text(date, format: .dateTime.day()).font(.callout.weight(.medium)).monospacedDigit()
        }
        .foregroundStyle(selected ? .primary : .secondary)
        .frame(minWidth: 48, minHeight: 48)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? .isSelected : [])

        if selected {
            label
                .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 16))
                .glassEffectID("selected", in: glass)
        } else {
            label
        }
    }
}
