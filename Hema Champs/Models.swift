import Foundation

public enum DisqualifiedSide: Int, Codable, Hashable {
    case none = 0
    case blue = 1   // Blue / left
    case red = 2    // Red / right

    public var label: String {
        switch self {
        case .none: return ""
        case .blue: return "Blue"
        case .red: return "Red"
        }
    }
}

struct Fencer: Identifiable, Hashable {
    var id: String { name }
    let name: String
    var elo: Double
    var matchesPlayed: Int
    var scoreFor: Int
    var scoreAgainst: Int
    var penalties: Int
    var disqualificationCount: Int
    var scoreDifferential: Int { scoreFor - scoreAgainst }
    var terminated: Bool
}

// A single side’s outcome in a match.
struct Result: Identifiable, Hashable {
    var id: String { fencer }
    let fencer: String
    let score: Int
    let penalties: Int
}

struct MatchRecord: Identifiable, Hashable {
    // Blue vs Red by definition throughout the app.
    var id: String { "\(blue.fencer)|\(red.fencer)" }

    let blue: Result
    let red: Result
    let disqualifiedSide: DisqualifiedSide
}

struct LeaderboardRow: Identifiable, Hashable {
    var id: String { name }
    let name: String
    let elo: Double
    let points: Int
    let scoreDifferential: Int
    let penalties: Int
    let matchesPlayed: Int
    let disqualifications: Int
    let terminated: Bool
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
    let blueName: String    // Blue
    let redName: String     // Red
    var blueScore: String = ""
    var redScore: String = ""
    var bluePenalties: String = "0"
    var redPenalties: String = "0"
}

// MARK: - DQ-aware outcome helpers (centralized, no redefinitions)

public enum MatchOutcome: Equatable {
    case win
    case loss
    case draw

    public var label: String {
        switch self {
        case .win: return "W"
        case .loss: return "L"
        case .draw: return "D"
        }
    }
}

extension MatchRecord {
    // Winner name considering DQ at equal scores; nil for true draw
    func winnerConsideringDQ() -> String? {
        if blue.score > red.score { return blue.fencer }
        if red.score > blue.score { return red.fencer }
        switch disqualifiedSide {
        case .blue: return red.fencer
        case .red: return blue.fencer
        case .none: return nil
        }
    }

    // Outcome from a given fencer’s perspective.
    func outcome(perspective fencerName: String?) -> MatchOutcome {
        if let winner = winnerConsideringDQ() {
            if let name = fencerName {
                return winner == name ? .win : .loss
            } else {
                return .draw
            }
        } else {
            return .draw
        }
    }

    func outcomeLabel(perspective fencerName: String?) -> String {
        outcome(perspective: fencerName).label
    }
}
