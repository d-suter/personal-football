import SwiftUI

struct TablesView: View {
    @AppStorage("tableLeague") private var leagueID = League.all[0].id
    @State private var groups: [TableGroup]?
    @State private var failed = false

    private var league: League { League.all.first { $0.id == leagueID } ?? League.all[0] }

    /// Every zone in the table, once each, from top to bottom.
    private var zones: [Zone] {
        var seen = Set<Zone>()
        return (groups ?? []).flatMap(\.rows).compactMap(\.zone).filter { seen.insert($0).inserted }
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(groups ?? []) { group in
                    Section {
                        // A plain row, so it scrolls away instead of overlapping the teams.
                        VStack(alignment: .leading, spacing: 8) {
                            if (groups?.count ?? 0) > 1 { Text(group.name) }
                            TableLine(
                                rank: "#", team: "Team", played: "P", difference: "GD", points: "Pts")
                        }
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(.secondary)
                        .listRowSeparator(.hidden)

                        ForEach(group.rows) { row in
                            TableLine(
                                rank: row.rank, teamID: row.teamID, team: row.team,
                                played: row.played, difference: row.difference, points: row.points,
                                zone: row.zone)
                        }
                    }
                    .listSectionSeparator(.hidden)
                }
                if !zones.isEmpty {
                    ZoneLegend(zones: zones).listRowSeparator(.hidden)
                }
            }
            .listStyle(.plain)
            .overlay {
                if failed, groups == nil {
                    LoadFailedView { await refresh() }
                } else if let groups, groups.isEmpty {
                    ContentUnavailableView("No table", systemImage: "list.number")
                } else if groups == nil {
                    ProgressView()
                }
            }
            .navigationTitle(league.name)
            .collapsingTitle()
            .toolbar {
                Menu("Competition", systemImage: "line.3.horizontal.decrease") {
                    Picker("Competition", selection: $leagueID) {
                        ForEach(League.all) { Text($0.name).tag($0.id) }
                    }
                }
            }
            .refreshable { await refresh() }
            .task(id: leagueID) {
                groups = nil
                failed = false
                await refresh()
            }
        }
    }

    private func refresh() async {
        do {
            let result = try await API.table(for: league)
            guard !Task.isCancelled else { return }
            groups = result
            failed = false
        } catch {
            if !Task.isCancelled { failed = true }
        }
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
