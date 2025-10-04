import Foundation

struct Fencer: Identifiable, Hashable {
    var id: String { name }
    let name: String
    var elo: Double
    var matchesPlayed: Int
    var touchesFor: Int
    var touchesAgainst: Int
    var penalties: Int

    var touchDifferential: Int { touchesFor - touchesAgainst }
}

struct MatchRecord: Identifiable, Hashable {
    var id: String { "\(fencerA)|\(fencerB)" } // matches table is unique per pair
    let fencerA: String
    let fencerB: String
    let scoreA: Int
    let scoreB: Int
    let penaltiesA: Int
    let penaltiesB: Int
}

struct LeaderboardRow: Identifiable, Hashable {
    var id: String { name }
    let name: String
    let elo: Double
    let points: Int
    let touchDifferential: Int
    let penalties: Int
    let matchesPlayed: Int
}

struct Pair: Hashable {
    let a: String
    let b: String

    init(_ f1: String, _ f2: String) {
        if f1 < f2 {
            a = f1; b = f2
        } else {
            a = f2; b = f1
        }
    }
}

struct OngoingMatch: Identifiable, Hashable {
    var id: UUID = UUID()
    let a: String
    let b: String
    var scoreA: String = ""
    var scoreB: String = ""
    var penaltiesA: String = "0"
    var penaltiesB: String = "0"
}
