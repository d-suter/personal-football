import SwiftUI

struct TablesView: View {
    @AppStorage("tableLeague") private var leagueID = League.all[0].id
    @State private var groups: [TableGroup]?
    @State private var failed = false

    private var league: League { League.all.first { $0.id == leagueID } ?? League.all[0] }

    var body: some View {
        NavigationStack {
            List {
                ForEach(groups ?? []) { group in
                    Section {
                        ForEach(group.rows) { row in
                            TableLine(
                                rank: row.rank, teamID: row.teamID, team: row.team,
                                played: row.played, difference: row.difference, points: row.points)
                        }
                    } header: {
                        VStack(alignment: .leading, spacing: 8) {
                            if (groups?.count ?? 0) > 1 { Text(group.name) }
                            TableLine(
                                rank: "#", team: "Team", played: "P", difference: "GD", points: "Pts")
                        }
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(.secondary)
                    }
                    .listSectionSeparator(.hidden)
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

    var body: some View {
        HStack(spacing: 8) {
            Text(rank).foregroundStyle(.secondary).frame(width: 28, alignment: .leading)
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
