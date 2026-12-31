import Foundation

/// Reads ESPN's public JSON endpoints. No key, account or custom headers needed.
enum API {
    private static let base = "https://site.api.espn.com/apis"

    // MARK: Matches

    static func matches(on day: Date, in leagues: [League]) async throws -> [LeagueMatches] {
        let interval = Calendar.current.dateInterval(of: .day, for: day)
            ?? DateInterval(start: day, duration: 86_400)
        return try await matches(
            in: leagues, from: interval.start, to: interval.end.addingTimeInterval(-1)
        ) {
            $0.date >= interval.start && $0.date < interval.end
        }
    }

    static func liveMatches(in leagues: [League]) async throws -> [LeagueMatches] {
        // Look back a few hours so matches that kicked off before midnight are included.
        try await matches(in: leagues, from: .now.addingTimeInterval(-5 * 3600), to: .now) { $0.status.isLive }
    }

    private static func matches(
        in leagues: [League], from start: Date, to end: Date,
        where include: @escaping @Sendable (Match) -> Bool
    ) async throws -> [LeagueMatches] {
        let days = Set([espnDate(start, "yyyyMMdd"), espnDate(end, "yyyyMMdd")])

        return try await withThrowingTaskGroup(of: (String, [Match]?).self) { group in
            for league in leagues {
                for day in days {
                    group.addTask {
                        // One failing competition shouldn't hide the others.
                        (league.id, try? await scoreboard(league, dates: day))
                    }
                }
            }

            var found: [String: [Match]] = [:]
            var anySucceeded = false
            for try await (id, matches) in group {
                guard let matches else { continue }
                anySucceeded = true
                found[id, default: []] += matches.filter(include)
            }
            try Task.checkCancellation()
            guard anySucceeded else { throw URLError(.cannotLoadFromNetwork) }

            return leagues.compactMap { league in
                guard let matches = found[league.id], !matches.isEmpty else { return nil }
                return LeagueMatches(
                    league: league,
                    matches: matches.sorted { ($0.date, $0.home.name) < ($1.date, $1.home.name) }
                )
            }
        }
    }

    /// Every match from last month to next month, in order.
    static func season(of league: League) async throws -> [Match] {
        let months = Set([-1, 0, 1].compactMap {
            Calendar.current.date(byAdding: .month, value: $0, to: .now)
        }.map { espnDate($0, "yyyyMM") })

        return try await withThrowingTaskGroup(of: [Match].self) { group in
            for month in months {
                group.addTask { try await scoreboard(league, dates: month) }
            }
            return try await group.reduce(into: []) { $0 += $1 }
                .sorted { ($0.date, $0.home.name) < ($1.date, $1.home.name) }
        }
    }

    private static func scoreboard(_ league: League, dates: String) async throws -> [Match] {
        let response: Scoreboard = try await get(
            "/site/v2/sports/soccer/\(league.id)/scoreboard?limit=400&dates=\(dates)")

        return (response.events ?? []).compactMap { event in
            guard let game = event.competitions.first,
                  let date = kickoff(event.date),
                  let home = game.competitors.first(where: { $0.homeAway == "home" }),
                  let away = game.competitors.first(where: { $0.homeAway == "away" })
            else { return nil }

            func side(_ competitor: Competitor) -> Match.Side {
                .init(
                    teamID: competitor.team.id,
                    name: competitor.team.shortDisplayName ?? competitor.team.displayName,
                    score: event.status.hasScore ? competitor.score : nil)
            }
            return Match(
                id: event.id, league: league, date: date,
                home: side(home), away: side(away), status: event.status,
                venue: game.venue?.fullName,
                broadcasters: (game.broadcasts ?? []).flatMap { $0.names ?? [] })
        }
    }

    // MARK: Match details

    static func details(for match: Match) async throws -> MatchDetails {
        let response: Summary = try await get(
            "/site/v2/sports/soccer/\(match.league.id)/summary?event=\(match.id)")
        let game = response.header?.competitions?.first
        let status = game?.status

        func score(_ side: String) -> String? {
            guard status?.hasScore == true else { return nil }
            return game?.competitors.first { $0.homeAway == side }?.score
        }

        let events = (response.keyEvents ?? []).compactMap { event -> MatchDetails.Event? in
            // Shoot-out kicks are not goals scored in the match.
            guard event.shootout != true, let kind = kind(of: event) else { return nil }
            return .init(
                id: event.id,
                minute: event.clock?.displayValue ?? "",
                player: event.participants?.first?.athlete?.displayName ?? event.type.text,
                team: event.team?.displayName ?? "",
                teamID: event.team?.id,
                kind: kind)
        }

        func values(_ side: String) -> [String: String] {
            let stats = response.boxscore?.teams?.first { $0.homeAway == side }?.statistics ?? []
            return Dictionary(
                stats.compactMap { stat in stat.displayValue.map { (stat.name, $0) } },
                uniquingKeysWith: { first, _ in first })
        }
        let home = values("home"), away = values("away")
        let stats = shownStats.compactMap { key, name -> MatchDetails.Stat? in
            guard let h = home[key], let a = away[key] else { return nil }
            let unit = key == "possessionPct" ? "%" : ""
            return .init(name: name, home: h + unit, away: a + unit)
        }

        func lineup(_ side: String, _ team: Match.Side) -> MatchDetails.Lineup? {
            guard let entry = response.rosters?.first(where: { $0.homeAway == side }),
                  let players = entry.roster, players.contains(where: { $0.starter == true })
            else { return nil }

            func list(starters: Bool) -> [MatchDetails.Player] {
                players.filter { ($0.starter == true) == starters }.map {
                    .init(
                        number: $0.jersey ?? "",
                        name: $0.athlete?.shortName ?? $0.athlete?.displayName ?? "–",
                        cameOn: $0.subbedIn == true, wentOff: $0.subbedOut == true)
                }
            }
            return .init(
                teamID: team.teamID, formation: entry.formation ?? "",
                starters: list(starters: true), bench: list(starters: false))
        }
        // Published about an hour before kick-off, so often missing for upcoming matches.
        var lineups: MatchDetails.Lineups?
        if let home = lineup("home", match.home), let away = lineup("away", match.away) {
            lineups = .init(home: home, away: away)
        }

        return MatchDetails(
            status: status, homeScore: score("home"), awayScore: score("away"),
            events: events, stats: status?.hasScore == true ? stats : [],
            lineups: lineups)
    }

    private static let shownStats = [
        ("possessionPct", "Possession"),
        ("totalShots", "Shots"),
        ("shotsOnTarget", "On target"),
        ("wonCorners", "Corners"),
        ("saves", "Saves"),
        ("foulsCommitted", "Fouls"),
        ("offsides", "Offsides"),
    ]

    private static func kind(of event: Summary.KeyEvent) -> MatchDetails.Kind? {
        let type = event.type.text.lowercased()
        if event.scoringPlay == true {
            if type.contains("own goal") { return .ownGoal }
            return type.contains("penalty") ? .penalty : .goal
        }
        if type.contains("red card") { return .red }
        if type.contains("yellow card") { return .yellow }
        return nil
    }

    // MARK: Tables

    static func table(for league: League) async throws -> [TableGroup] {
        let response: Standings = try await get("/v2/sports/soccer/\(league.id)/standings")
        return (response.children ?? []).map { group in
            let rows = (group.standings?.entries ?? []).map { entry in
                func stat(_ name: String) -> String {
                    entry.stats.first { $0.name == name }?.displayValue ?? "–"
                }
                return TableRow(
                    id: entry.team.id, rank: stat("rank"), teamID: entry.team.id,
                    team: entry.team.shortDisplayName ?? entry.team.displayName,
                    played: stat("gamesPlayed"), difference: stat("pointDifferential"),
                    points: stat("points"),
                    zone: entry.note?.description.map(Zone.init(description:)))
            }
            return TableGroup(
                name: group.name,
                rows: rows.sorted { (Int($0.rank) ?? .max) < (Int($1.rank) ?? .max) })
        }
    }

    // MARK: Scorers and news

    static func scorers(in league: League) async throws -> (goals: [Scorer], assists: [Scorer]) {
        let response: Statistics = try await get("/site/v2/sports/soccer/\(league.id)/statistics")

        func leaders(_ name: String) -> [Scorer] {
            (response.stats?.first { $0.name == name }?.leaders ?? []).map {
                Scorer(
                    id: $0.athlete.id, name: $0.athlete.displayName,
                    teamID: $0.athlete.team?.id, team: $0.athlete.team?.displayName ?? "",
                    count: Int($0.value))
            }
        }
        return (leaders("goalsLeaders"), leaders("assistsLeaders"))
    }

    static func news(about league: League) async throws -> [Article] {
        let response: News = try await get("/site/v2/sports/soccer/\(league.id)/news?limit=20")
        return (response.articles ?? []).compactMap { article in
            // "Media" entries are video clips.
            guard article.type != "Media",
                  let url = article.links?.web?.href.flatMap(URL.init(string:))
            else { return nil }
            return Article(
                headline: article.headline,
                published: article.published.flatMap { try? Date($0, strategy: .iso8601) },
                url: url)
        }
    }

    // MARK: Helpers

    private static func get<T: Decodable>(_ path: String) async throws -> T {
        guard let url = URL(string: base + path) else { throw URLError(.badURL) }
        let request = URLRequest(
            url: url, cachePolicy: .reloadRevalidatingCacheData, timeoutInterval: 15)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(T.self, from: data)
    }

    /// ESPN groups matches by US Eastern day, which can differ from the local one.
    private static func espnDate(_ date: Date, _ format: String) -> String {
        formatter(format, zone: "America/New_York").string(from: date)
    }

    /// Kick-off times look like "2026-12-30T19:30Z", without seconds.
    private static func kickoff(_ text: String) -> Date? {
        formatter("yyyy-MM-dd'T'HH:mmX", zone: "UTC").date(from: text)
    }

    private static func formatter(_ format: String, zone: String) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: zone)
        formatter.dateFormat = format
        return formatter
    }
}

// MARK: - Response shapes

private struct Team: Decodable {
    let id: String
    let displayName: String
    let shortDisplayName: String?
}

private struct Competitor: Decodable {
    let homeAway: String
    let score: String?
    let team: Team
}

private struct Scoreboard: Decodable {
    let events: [Event]?

    struct Event: Decodable {
        let id: String
        let date: String
        let status: Status
        let competitions: [Competition]
    }
    struct Competition: Decodable {
        let competitors: [Competitor]
        let venue: Venue?
        let broadcasts: [Broadcast]?
    }
    struct Venue: Decodable { let fullName: String? }
    struct Broadcast: Decodable { let names: [String]? }
}

private struct Summary: Decodable {
    let header: Header?
    let keyEvents: [KeyEvent]?
    let boxscore: Boxscore?
    let rosters: [Roster]?

    struct Header: Decodable { let competitions: [Competition]? }
    struct Competition: Decodable {
        let status: Status?
        let competitors: [Competitor]
    }
    struct KeyEvent: Decodable {
        let id: String
        let type: Kind
        let clock: Clock?
        let scoringPlay: Bool?
        let shootout: Bool?
        let team: EventTeam?
        let participants: [Participant]?
    }
    struct Kind: Decodable { let text: String }
    struct Clock: Decodable { let displayValue: String? }
    struct EventTeam: Decodable {
        let id: String?
        let displayName: String?
    }
    struct Participant: Decodable { let athlete: Athlete? }
    struct Athlete: Decodable {
        let displayName: String?
        let shortName: String?
    }
    struct Roster: Decodable {
        let homeAway: String?
        let formation: String?
        let roster: [Player]?
    }
    struct Player: Decodable {
        let starter: Bool?
        let jersey: String?
        let athlete: Athlete?
        let subbedIn: Bool?
        let subbedOut: Bool?
    }
    struct Boxscore: Decodable { let teams: [TeamStats]? }
    struct TeamStats: Decodable {
        let homeAway: String?
        let statistics: [Statistic]?
    }
    struct Statistic: Decodable {
        let name: String
        let displayValue: String?
    }
}

private struct Statistics: Decodable {
    let stats: [Category]?

    struct Category: Decodable {
        let name: String
        let leaders: [Leader]?
    }
    struct Leader: Decodable {
        let value: Double
        let athlete: Athlete
    }
    struct Athlete: Decodable {
        let id: String
        let displayName: String
        let team: Club?
    }
    struct Club: Decodable {
        let id: String?
        let displayName: String?
    }
}

private struct News: Decodable {
    let articles: [Item]?

    struct Item: Decodable {
        let type: String?
        let headline: String
        let published: String?
        let links: Links?
    }
    struct Links: Decodable { let web: Web? }
    struct Web: Decodable { let href: String? }
}

private struct Standings: Decodable {
    let children: [Group]?

    struct Group: Decodable {
        let name: String
        let standings: Table?
    }
    struct Table: Decodable { let entries: [Entry]? }
    struct Entry: Decodable {
        let team: Team
        let stats: [Stat]
        let note: Note?
    }
    struct Note: Decodable { let description: String? }
    struct Stat: Decodable {
        let name: String?
        let displayValue: String?
    }
}
