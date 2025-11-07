import Foundation

public enum DisqualifiedSide: Int, Codable, Hashable {
    case none = 0
    case a = 1   // Blue / left
    case b = 2   // Red / right

    public var label: String {
        switch self {
        case .none: return ""
        case .a: return "Blue"
        case .b: return "Red"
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
}

struct MatchRecord: Identifiable, Hashable {
    var id: String { "\(fencerA)|\(fencerB)" }
    let fencerA: String
    let fencerB: String
    let scoreA: Int
    let scoreB: Int
    let penaltiesA: Int
    let penaltiesB: Int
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
        if scoreA > scoreB { return fencerA }
        if scoreB > scoreA { return fencerB }
        switch disqualifiedSide {
        case .a: return fencerB
        case .b: return fencerA
        case .none: return nil
        }
    }

    // Outcome from a given fencer’s perspective.
    // If perspective is nil, this will return .draw when scores are equal and no DQ;
    // for a decided match without a perspective, use winnerConsideringDQ() directly.
    func outcome(perspective fencerName: String?) -> MatchOutcome {
        if let winner = winnerConsideringDQ() {
            if let name = fencerName {
                return winner == name ? .win : .loss
            } else {
                // Non-perspective contexts should use winnerConsideringDQ if they need W/L.
                return .draw
            }
        } else {
            return .draw
        }
    }

    // Convenience label for UI (W/L/D) from a perspective
    func outcomeLabel(perspective fencerName: String?) -> String {
        outcome(perspective: fencerName).label
    }
}
