import SwiftUI

struct MatchView: View {
    let match: Match

    @State private var details: MatchDetails?
    @State private var failed = false

    private var status: Status { details?.status ?? match.status }

    var body: some View {
        List {
            header.listRowSeparator(.hidden)

            if let details {
                if !details.events.isEmpty {
                    section("Events") {
                        ForEach(details.events) { EventRow(event: $0) }
                    }
                }
                if !details.stats.isEmpty {
                    section("Stats") {
                        ForEach(details.stats) { StatRow(stat: $0) }
                    }
                }
            } else if failed {
                Text("Couldn’t load match details. Pull to retry.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .listRowSeparator(.hidden)
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .listRowSeparator(.hidden)
            }

            section("Info") {
                LabeledContent("Kick-off") {
                    Text(match.date, format: .dateTime.weekday().day().month().hour().minute())
                }
                if let venue = match.venue { LabeledContent("Venue", value: venue) }
                if !match.broadcasters.isEmpty {
                    LabeledContent("TV (US)", value: match.broadcasters.formatted(.list(type: .and)))
                }
            }
        }
        .listStyle(.plain)
        .navigationTitle(match.league.name)
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await refresh() }
        .task {
            while !Task.isCancelled {
                await refresh()
                try? await Task.sleep(for: .seconds(status.isLive ? 30 : 120))
            }
        }
    }

    private var header: some View {
        VStack(spacing: 12) {
            StatusLabel(match: match, status: status).font(.subheadline)
            HStack(spacing: 12) {
                team(match.home)
                if status.hasScore {
                    Text("\(details?.homeScore ?? match.home.score ?? "0") – \(details?.awayScore ?? match.away.score ?? "0")")
                        .font(.largeTitle.weight(.semibold))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .fixedSize()
                } else {
                    Text("vs").foregroundStyle(.secondary)
                }
                team(match.away)
            }
            .font(.headline)
        }
        .padding(.vertical, 24)
        .accessibilityElement(children: .combine)
    }

    private func team(_ side: Match.Side) -> some View {
        VStack(spacing: 10) {
            Crest(teamID: side.teamID, size: 64)
            Text(side.name).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }

    private func section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        Section {
            content()
        } header: {
            Text(title).font(.footnote.weight(.medium)).foregroundStyle(Color(.secondaryLabel))
        }
        .listSectionSeparator(.hidden)
    }

    private func refresh() async {
        do {
            let result = try await API.details(for: match)
            guard !Task.isCancelled else { return }
            withAnimation { details = result }
            failed = false
        } catch {
            if !Task.isCancelled { failed = true }
        }
    }
}

private struct EventRow: View {
    let event: MatchDetails.Event

    var body: some View {
        HStack(spacing: 12) {
            Text(event.minute)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .frame(minWidth: 52, alignment: .leading)
            if let teamID = event.teamID { Crest(teamID: teamID) }
            VStack(alignment: .leading, spacing: 2) {
                Text(event.player)
                Text(event.team).font(.footnote).foregroundStyle(.secondary)
            }
            Spacer()
            icon
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var icon: some View {
        switch event.kind {
        case .goal: Image(systemName: "soccerball").accessibilityLabel("Goal")
        case .penalty: labelled("Penalty")
        case .ownGoal: labelled("Own goal")
        case .yellow: card(.yellow).accessibilityLabel("Yellow card")
        case .red: card(.red).accessibilityLabel("Red card")
        }
    }

    private func labelled(_ text: String) -> some View {
        HStack(spacing: 6) {
            Text(text).font(.footnote).foregroundStyle(.secondary)
            Image(systemName: "soccerball").accessibilityHidden(true)
        }
    }

    private func card(_ color: Color) -> some View {
        Image(systemName: "rectangle.portrait.fill").foregroundStyle(color)
    }
}

private struct StatRow: View {
    let stat: MatchDetails.Stat

    var body: some View {
        HStack {
            Text(stat.home).frame(maxWidth: .infinity, alignment: .leading)
            Text(stat.name).font(.footnote).foregroundStyle(.secondary)
            Text(stat.away).frame(maxWidth: .infinity, alignment: .trailing)
        }
        .monospacedDigit()
        .accessibilityElement(children: .combine)
    }
}
