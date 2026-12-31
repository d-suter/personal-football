import SwiftUI

/// Everything about one competition on a single page.
struct LeagueView: View {
    let league: League

    @State private var table: [TableGroup]?
    @State private var matches: [Match]?
    @State private var goals: [Scorer] = []
    @State private var assists: [Scorer] = []
    @State private var news: [Article] = []
    @State private var failed = false
    @AppStorage(Setting.news) private var showsNews = true

    var body: some View {
        NavigationStack {
            List {
                ForEach(table ?? []) { TableSection(group: $0) }
                matchSection("Live", live)
                matchSection("Upcoming", upcoming)
                matchSection("Results", results)
                ScorerSection(title: "Top scorers", scorers: goals)
                ScorerSection(title: "Top assists", scorers: assists)
                if showsNews { NewsSection(articles: news) }
            }
            .listStyle(.plain)
            .navigationLinkIndicatorVisibility(.hidden)
            .overlay {
                if table == nil, matches == nil {
                    if failed {
                        LoadFailedView { await refreshAll() }
                    } else {
                        ProgressView()
                    }
                }
            }
            .navigationTitle(league.name)
            .collapsingTitle()
            .navigationDestination(for: Match.self) { MatchView(match: $0) }
            .refreshable { await refreshAll() }
            .task {
                await refreshAll()
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(live.isEmpty ? 300 : 30))
                    if !Task.isCancelled { await refreshScores() }
                }
            }
        }
    }

    // MARK: Matches

    private var live: [Match] { (matches ?? []).filter(\.status.isLive) }
    private var upcoming: [Match] { Array((matches ?? []).filter(\.status.isUpcoming).prefix(5)) }
    private var results: [Match] {
        (matches ?? []).filter { !$0.status.isLive && $0.status.hasScore }.suffix(5).reversed()
    }

    @ViewBuilder private func matchSection(_ title: String, _ matches: [Match]) -> some View {
        if !matches.isEmpty {
            Section {
                SectionHeading(title)
                ForEach(matches) { match in
                    NavigationLink(value: match) { MatchRow(match: match, showsDay: true) }
                }
            }
            .listSectionSeparator(.hidden)
        }
    }

    // MARK: Loading

    private func refreshAll() async {
        async let scores: Void = refreshScores()
        async let extras: Void = refreshExtras()
        _ = await (scores, extras)
    }

    /// The parts that change during matches. Each keeps its last good data if a request fails.
    private func refreshScores() async {
        async let newTable = try? API.table(for: league)
        async let newMatches = try? API.season(of: league)
        let (table, matches) = await (newTable, newMatches)
        guard !Task.isCancelled else { return }
        if let table { self.table = table }
        if let matches { self.matches = matches }
        failed = table == nil && matches == nil
    }

    private func refreshExtras() async {
        async let newScorers = try? API.scorers(in: league)
        async let newArticles = try? API.news(about: league)
        let (scorers, articles) = await (newScorers, newArticles)
        guard !Task.isCancelled else { return }
        if let scorers { (goals, assists) = scorers }
        if let articles { news = articles }
    }
}

// MARK: - Table

private struct TableSection: View {
    let group: TableGroup
    @AppStorage(Setting.fullTables) private var fullTables = false
    /// Set once the button is used; until then the setting decides.
    @State private var choice: Bool?

    private var expanded: Bool { choice ?? fullTables }

    private static let preview = 6

    var body: some View {
        Section {
            SectionHeading("Table")
            TableLine(rank: "#", team: "Team", played: "P", difference: "GD", points: "Pts")
                .font(.footnote.weight(.medium))
                .foregroundStyle(.secondary)
                .listRowSeparator(.hidden)
            ForEach(expanded ? group.rows : Array(group.rows.prefix(Self.preview))) { row in
                TableLine(
                    rank: row.rank, teamID: row.teamID, team: row.team,
                    played: row.played, difference: row.difference, points: row.points,
                    zone: row.zone)
            }
            if expanded, !zones.isEmpty {
                ZoneLegend(zones: zones).listRowSeparator(.hidden)
            }
            if group.rows.count > Self.preview {
                ExpandButton(
                    expanded: Binding { expanded } set: { choice = $0 }, more: "Show full table")
            }
        }
        .listSectionSeparator(.hidden)
        .onChange(of: fullTables) { choice = nil }
    }

    /// Every zone in the table, once each, from top to bottom.
    private var zones: [Zone] {
        var seen = Set<Zone>()
        return group.rows.compactMap(\.zone).filter { seen.insert($0).inserted }
    }
}

private struct ExpandButton: View {
    @Binding var expanded: Bool
    let more: String

    var body: some View {
        Button(expanded ? "Show less" : more) {
            withAnimation(.snappy) { expanded.toggle() }
        }
        .font(.footnote.weight(.medium))
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity)
        .listRowSeparator(.hidden)
    }
}

private struct TableLine: View {
    let rank: String
    var teamID: String?
    let team, played, difference, points: String
    var zone: Zone?

    var body: some View {
        HStack(spacing: 8) {
            ZoneBar(zone: zone)
            Text(rank).foregroundStyle(.secondary).frame(width: 24, alignment: .leading)
            if let teamID { Crest(teamID: teamID) }
            Text(team).lineLimit(1)
            Spacer()
            Text(played).foregroundStyle(.secondary).frame(width: 32, alignment: .trailing)
            Text(difference).foregroundStyle(.secondary).frame(width: 40, alignment: .trailing)
            Text(points).fontWeight(.semibold).frame(width: 36, alignment: .trailing)
        }
        .monospacedDigit()
        .accessibilityElement(children: .combine)
    }
}

private struct ZoneBar: View {
    let zone: Zone?

    var body: some View {
        Capsule()
            .fill(zone?.kind.color ?? .clear)
            .frame(width: 3, height: 20)
            .accessibilityHidden(zone == nil)
            .accessibilityLabel(zone?.name ?? "")
    }
}

private struct ZoneLegend: View {
    let zones: [Zone]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(zones, id: \.self) { zone in
                HStack(spacing: 8) {
                    ZoneBar(zone: zone).accessibilityHidden(true)
                    Text(zone.name).font(.footnote).foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 16)
    }
}

private extension Zone.Kind {
    var color: Color {
        switch self {
        case .champions: .blue
        case .championsQualifying: .cyan
        case .europa: .orange
        case .europaQualifying: .yellow
        case .conference: .green
        case .advance: .green
        case .playoff: .mint
        case .dropPlayoff: .pink.opacity(0.5)
        case .drop: .red
        case .other: .gray
        }
    }
}

// MARK: - Scorers and news

private struct ScorerSection: View {
    let title: String
    let scorers: [Scorer]
    @State private var expanded = false

    var body: some View {
        if !scorers.isEmpty {
            Section {
                SectionHeading(title)
                ForEach(scorers.prefix(expanded ? 20 : 5)) { scorer in
                    HStack(spacing: 12) {
                        if let teamID = scorer.teamID { Crest(teamID: teamID) }
                        VStack(alignment: .leading, spacing: 2) {
                            Text(scorer.name)
                            Text(scorer.team).font(.footnote).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(scorer.count, format: .number).fontWeight(.semibold).monospacedDigit()
                    }
                    .accessibilityElement(children: .combine)
                }
                if scorers.count > 5 { ExpandButton(expanded: $expanded, more: "Show more") }
            }
            .listSectionSeparator(.hidden)
        }
    }
}

private struct NewsSection: View {
    let articles: [Article]
    @Environment(\.openURL) private var openURL

    var body: some View {
        if !articles.isEmpty {
            Section {
                SectionHeading("News")
                ForEach(articles.prefix(5)) { article in
                    Button {
                        openURL(article.url, prefersInApp: true)
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(article.headline).multilineTextAlignment(.leading)
                            if let published = article.published {
                                Text(published, format: .relative(presentation: .named))
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }
            }
            .listSectionSeparator(.hidden)
        }
    }
}
