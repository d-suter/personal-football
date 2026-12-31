import Foundation

struct League: Identifiable, Hashable {
    let id: String
    let name: String

    // IDs are ESPN league slugs.
    static let premier = League(id: "eng.1", name: "Premier League")
    static let champions = League(id: "uefa.champions", name: "Champions League")
    static let all = [premier, champions]
}

struct Match: Identifiable, Hashable {
    let id: String
    let league: League
    let date: Date
    let home: Side
    let away: Side
    let status: Status
    let venue: String?
    let broadcasters: [String]

    struct Side: Hashable {
        let teamID: String
        let name: String
        let score: String?
    }
}

struct LeagueMatches: Identifiable {
    let league: League
    let matches: [Match]
    var id: String { league.id }
}

struct Status: Decodable, Hashable {
    let type: Kind

    struct Kind: Decodable, Hashable {
        let state: String
        let completed: Bool?
        let shortDetail: String?
    }

    var isLive: Bool { type.state == "in" }
    /// False for upcoming, postponed and cancelled matches, which report a meaningless 0–0.
    var hasScore: Bool { isLive || type.completed == true }
    var isUpcoming: Bool { type.state == "pre" }
    var label: String { type.shortDetail ?? "" }
}

struct MatchDetails {
    let status: Status?
    let homeScore: String?
    let awayScore: String?
    let events: [Event]
    let stats: [Stat]
    let lineups: Lineups?

    struct Event: Identifiable {
        let id: String
        let minute: String
        let player: String
        let team: String
        let teamID: String?
        let kind: Kind
    }

    enum Kind {
        case goal, ownGoal, penalty, yellow, red
    }

    struct Lineups {
        let home: Lineup
        let away: Lineup
    }

    struct Lineup {
        let teamID: String
        let formation: String
        let starters: [Player]
        let bench: [Player]
    }

    struct Player: Hashable {
        let number: String
        let name: String
        let cameOn: Bool
        let wentOff: Bool
    }

    struct Stat: Identifiable {
        let name: String
        let home: String
        let away: String
        var id: String { name }
    }
}

struct Scorer: Identifiable {
    let id: String
    let name: String
    let teamID: String?
    let team: String
    let count: Int
}

struct Article: Identifiable {
    let headline: String
    let published: Date?
    let url: URL
    var id: URL { url }
}

struct TableGroup: Identifiable {
    let name: String
    let rows: [TableRow]
    var id: String { name }
}

struct TableRow: Identifiable {
    let id: String
    let rank: String
    let teamID: String
    let team: String
    let played: String
    let difference: String
    let points: String
    let zone: Zone?
}

/// What a table position leads to, such as "Champions League" or "Relegation".
struct Zone: Hashable {
    let name: String
    let kind: Kind

    enum Kind {
        case champions, championsQualifying, europa, europaQualifying, conference
        case advance, playoff, dropPlayoff, drop, other
    }

    /// ESPN describes each zone in words. Its own colours are too alike to tell apart.
    init(description: String) {
        let short = description
            .replacing("Qualifies for ", with: "")
            .replacing("Relegated", with: "Relegation")
        name = short.prefix(1).uppercased() + short.dropFirst()
        let text = description.lowercased()
        let isPartial = text.contains("qualifying") || text.contains("playoff")

        kind = if text.contains("relegat") { isPartial ? .dropPlayoff : .drop }
        else if text.contains("eliminated") { .drop }
        else if text.contains("champions league") { isPartial ? .championsQualifying : .champions }
        else if text.contains("europa league") { isPartial ? .europaQualifying : .europa }
        else if text.contains("conference league") { .conference }
        else if text.contains("wild card") || text.contains("unseeded") { .europaQualifying }
        else if text.contains("round of 16") || text.contains("round one") || text == "promotion" { .advance }
        else if isPartial { .playoff }
        else { .other }
    }
}
