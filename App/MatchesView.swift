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
                    SectionHeading(group.league.name)
                    ForEach(group.matches) { match in
                        NavigationLink(value: match) { MatchRow(match: match) }
                    }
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
        .collapsingTitle()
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

/// A plain row rather than a list header, which would stick and overlap the rows below it.
struct SectionHeading: View {
    let title: String

    init(_ title: String) { self.title = title }

    var body: some View {
        Text(title)
            .font(.footnote.weight(.medium))
            .foregroundStyle(.secondary)
            .padding(.top, 16)
            .listRowSeparator(.hidden)
            .accessibilityAddTraits(.isHeader)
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

/// A week back and two weeks ahead. The day in the middle is always the selected one.
struct DayStrip: View {
    @Binding var day: Date

    /// Follows the scroll position; `day` only changes once scrolling settles,
    /// so passing over a day doesn't load its matches.
    @State private var centered: Date?
    @State private var isScrolling = false

    private static let cellWidth: CGFloat = 52

    init(day: Binding<Date>) {
        _day = day
        _centered = State(initialValue: day.wrappedValue)
    }

    private var days: [Date] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        return (-7...14).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }
    }

    var body: some View {
        GeometryReader { geometry in
            ScrollViewReader { proxy in
                ScrollView(.horizontal) {
                    HStack(spacing: 4) {
                        ForEach(days, id: \.self) { date in
                            Button {
                                withAnimation(.snappy) { centered = date }
                                day = date
                            } label: {
                                cell(date)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollIndicators(.hidden)
                .scrollTargetBehavior(.viewAligned)
                .scrollPosition(id: $centered)
                // Lets the first and last day reach the middle too.
                .contentMargins(
                    .horizontal, max(0, (geometry.size.width - Self.cellWidth) / 2), for: .scrollContent)
                .onScrollPhaseChange { _, phase in
                    isScrolling = phase != .idle
                    commit()
                }
                .onChange(of: centered) { commit() }
                // The initial scroll position isn't applied until the width is known.
                .onChange(of: geometry.size.width, initial: true) {
                    proxy.scrollTo(day, anchor: .center)
                }
            }
        }
        .frame(height: 52)
        .background {
            RoundedRectangle(cornerRadius: 14)
                .fill(Color(.secondarySystemFill))
                .frame(width: Self.cellWidth)
        }
        .padding(.vertical, 6)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .sensoryFeedback(.selection, trigger: centered)
    }

    private func commit() {
        if !isScrolling, let centered, centered != day { day = centered }
    }

    private func cell(_ date: Date) -> some View {
        let selected = date == centered
        return VStack(spacing: 2) {
            Text(date, format: .dateTime.weekday(.abbreviated)).font(.caption2)
            Text(date, format: .dateTime.day()).font(.callout.weight(.medium)).monospacedDigit()
        }
        .foregroundStyle(selected ? .primary : .secondary)
        .frame(width: Self.cellWidth, height: 52)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
