import Foundation

struct League: Identifiable, Hashable {
    let id: String
    let name: String

    /// Add or remove competitions here. IDs are ESPN league slugs.
    static let all = [
        League(id: "eng.1", name: "Premier League"),
        League(id: "uefa.champions", name: "Champions League"),
        League(id: "esp.1", name: "La Liga"),
        League(id: "ger.1", name: "Bundesliga"),
        League(id: "ita.1", name: "Serie A"),
        League(id: "fra.1", name: "Ligue 1"),
        League(id: "uefa.europa", name: "Europa League"),
        League(id: "ned.1", name: "Eredivisie"),
        League(id: "por.1", name: "Primeira Liga"),
        League(id: "sco.1", name: "Scottish Premiership"),
        League(id: "eng.2", name: "Championship"),
        League(id: "usa.1", name: "MLS"),
    ]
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

    struct Stat: Identifiable {
        let name: String
        let home: String
        let away: String
        var id: String { name }
    }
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
}
