import Foundation
import SQLite

final class TournamentDB {

    private let db: Connection

    // Tables
    private let fencers = Table("fencers")
    private let matches = Table("matches")

    // Fencer columns
    private let f_name = Expression<String>("name")
    private let f_initialElo = Expression<Double>("initial_elo")
    private let f_elo = Expression<Double>("elo")
    private let f_matchesPlayed = Expression<Int>("matches_played")
    private let f_penalties = Expression<Int>("penalties")
    private let f_scoreFor = Expression<Int>("score_for")
    private let f_scoreAgainst = Expression<Int>("score_against")
    private let f_disqualifications = Expression<Int>("disqualifications")
    private let f_terminated = Expression<Bool>("terminated")

    // Match columns (explicit Blue/Red orientation)
    private let m_id = Expression<Int64>("id")
    private let m_blueFencer = Expression<String>("blue_fencer")
    private let m_redFencer = Expression<String>("red_fencer")
    private let m_blueScore = Expression<Int>("blue_score")
    private let m_redScore = Expression<Int>("red_score")
    private let m_bluePenalties = Expression<Int>("blue_penalties")
    private let m_redPenalties = Expression<Int>("red_penalties")
    private let m_disqualifiedSide = Expression<Int>("disqualified_side") // 0 none, 1 blue, 2 red

    // Canonical unordered pair to prevent rematches regardless of colors
    private let m_pairFirst = Expression<String>("pair_first")
    private let m_pairSecond = Expression<String>("pair_second")

    // Explicit match result: 0 = draw, 1 = blue win, 2 = red win
    private let m_result = Expression<Int>("result")

    init(path: String) throws {
        db = try Connection(path)
        try createSchema()
    }

    private func createSchema() throws {
        // Fencers
        try db.run(fencers.create(ifNotExists: true) { t in
            t.column(f_name, primaryKey: true)
            t.column(f_elo)
            t.column(f_initialElo, defaultValue: 1.0)
            t.column(f_matchesPlayed, defaultValue: 0)
            t.column(f_penalties, defaultValue: 0)
            t.column(f_scoreFor, defaultValue: 0)
            t.column(f_scoreAgainst, defaultValue: 0)
            t.column(f_disqualifications, defaultValue: 0)
            t.column(f_terminated, defaultValue: false)
        })

        // Matches, explicit blue/red, with unordered pair uniqueness and explicit result
        try db.run(matches.create(ifNotExists: true) { m in
            m.column(m_id, primaryKey: .autoincrement)
            m.column(m_blueFencer)
            m.column(m_redFencer)
            m.column(m_blueScore)
            m.column(m_redScore)
            m.column(m_bluePenalties, defaultValue: 0)
            m.column(m_redPenalties, defaultValue: 0)
            m.column(m_disqualifiedSide, defaultValue: 0)
            m.column(m_pairFirst)
            m.column(m_pairSecond)
            m.column(m_result, defaultValue: 0)

            m.foreignKey(m_blueFencer, references: fencers, f_name, delete: .cascade)
            m.foreignKey(m_redFencer, references: fencers, f_name, delete: .cascade)
            m.check(m_blueFencer != m_redFencer)

            m.unique(m_pairFirst, m_pairSecond)
        })
    }

    // MARK: - Fencers

    func addFencer(name: String, elo: Double) throws {
        let insert = fencers.insert(
            f_name <- name,
            f_elo <- elo
        )
        try db.run(insert)
    }
    
    func terminateFencer(name: String) throws {
        let row = fencers.filter(f_name == name)
        try db.run(row.update(f_terminated <- true))
    }

    // Snapshot current Elo as the initial baseline to be used for future recomputations.
    func setInitialEloFromCurrent() throws {
        try db.run(fencers.update(f_initialElo <- f_elo))
    }
    
    func setElo(name: String, elo: Double) throws {
        let row = fencers.filter(f_name == name)
        try db.run(row.update(f_elo <- elo))
    }
    
    // Reset f_elo from f_initialElo, then replay all matches in chronological order to recompute Elo.
    func recomputeEloFromMatchesUsingInitialBaseline() throws {
        // Reset elo to initial elo for all fencers
        try db.run(fencers.update(f_elo <- f_initialElo))

        // Replay matches in insertion order
        for row in try db.prepare(matches.order(m_id.asc)) {
            let blue = row[m_blueFencer]
            let red = row[m_redFencer]
            let blueScore = row[m_blueScore]
            let redScore = row[m_redScore]
            let dqRaw = row[m_disqualifiedSide]

            // Fetch current Elo for both
            guard
                let rowA = try db.pluck(fencers.filter(f_name == blue)),
                let rowB = try db.pluck(fencers.filter(f_name == red))
            else { continue }

            let currentA = rowA[f_elo]
            let currentB = rowB[f_elo]

            // Map to Elo input scores: DQ => 1/0 based on who was DQ’d; otherwise use actual scores
            let (scoreA, scoreB): (Int, Int)
            if dqRaw == DisqualifiedSide.blue.rawValue {
                (scoreA, scoreB) = (0, 1)
            } else if dqRaw == DisqualifiedSide.red.rawValue {
                (scoreA, scoreB) = (1, 0)
            } else {
                (scoreA, scoreB) = (blueScore, redScore)
            }

            let (newA, newB) = EloCalculator.update(ratingA: currentA, ratingB: currentB, scoreA: scoreA, scoreB: scoreB)

            try db.run(fencers.filter(f_name == blue).update(f_elo <- newA))
            try db.run(fencers.filter(f_name == red).update(f_elo <- newB))
        }
    }

    func getFencers() throws -> [Fencer] {
        try db.prepare(fencers).map { row in
            Fencer(
                name: row[f_name],
                elo: row[f_elo],
                matchesPlayed: row[f_matchesPlayed],
                scoreFor: row[f_scoreFor],
                scoreAgainst: row[f_scoreAgainst],
                penalties: row[f_penalties],
                disqualificationCount: row[f_disqualifications],
                terminated: row[f_terminated]
            )
        }
    }

    // MARK: - Matches

    func getAllMatches() throws -> [MatchRecord] {
        try db.prepare(matches).map { row in
            let dq = DisqualifiedSide(rawValue: row[m_disqualifiedSide]) ?? .none
            let blue = Result(fencer: row[m_blueFencer],
                              score: row[m_blueScore],
                              penalties: row[m_bluePenalties])
            let red = Result(fencer: row[m_redFencer],
                             score: row[m_redScore],
                             penalties: row[m_redPenalties])
            let result = MatchResult(rawValue: row[m_result]) ?? .draw
            return MatchRecord(blue: blue, red: red, disqualifiedSide: dq, result: result)
        }
    }

    func hasMatchBetween(_ a: String, _ b: String) throws -> Bool {
        let (fa, fb) = a < b ? (a, b) : (b, a)
        let q = matches.filter(m_pairFirst == fa && m_pairSecond == fb)
        return try db.pluck(q) != nil
    }

    // Unified match recording (normal or DQ)
    enum DQSide { case blue, red }

    /// Records a match, with optional DQ. Handles all logic and stats.
    func recordMatch(
        blue: String,
        red: String,
        blueScore: Int,
        redScore: Int,
        bluePenalties: Int = 0,
        redPenalties: Int = 0,
        dqSide: DQSide? = nil
    ) throws {
        let (pf, ps) = blue < red ? (blue, red) : (red, blue)
        let finalBlue = blueScore
        let finalRed = redScore

        let disqualifiedRaw: Int
        let result: MatchResult

        if let dq = dqSide {
            switch dq {
            case .blue:
                disqualifiedRaw = DisqualifiedSide.blue.rawValue
                result = .redWin
            case .red:
                disqualifiedRaw = DisqualifiedSide.red.rawValue
                result = .blueWin
            }
        } else {
            disqualifiedRaw = DisqualifiedSide.none.rawValue
            if blueScore > redScore {
                result = .blueWin
            } else if blueScore < redScore {
                result = .redWin
            } else {
                result = .draw
            }
        }

        let insert = matches.insert(
            m_blueFencer <- blue,
            m_redFencer <- red,
            m_blueScore <- finalBlue,
            m_redScore <- finalRed,
            m_bluePenalties <- bluePenalties,
            m_redPenalties <- redPenalties,
            m_disqualifiedSide <- disqualifiedRaw,
            m_pairFirst <- pf,
            m_pairSecond <- ps,
            m_result <- result.rawValue
        )
        try db.run(insert)

        try updateFencerAfterMatch(name: blue, scored: finalBlue, received: finalRed, penalties: bluePenalties)
        try updateFencerAfterMatch(name: red, scored: finalRed, received: finalBlue, penalties: redPenalties)

        // Increment DQ on the DQ'd fencer
        if let dq = dqSide {
            let dqName = (dq == .blue) ? blue : red
            try incrementDQ(for: dqName)
        }

        // Elo: assign win/loss as per result for DQ, or by score otherwise
        let matchScoreForElo: (Int, Int)
        if dqSide != nil {
            matchScoreForElo = (result == .blueWin ? (1, 0) : (result == .redWin ? (0, 1) : (1, 1)))
        } else {
            matchScoreForElo = (finalBlue, finalRed)
        }
        try updateEloAfterMatch(a: blue, b: red, scoreA: matchScoreForElo.0, scoreB: matchScoreForElo.1)
    }
   
    func deleteMatch(blue: String, red: String) throws {
        let (pf, ps) = blue < red ? (blue, red) : (red, blue)
        let q = matches.filter(m_pairFirst == pf && m_pairSecond == ps)
        try db.run(q.delete())
        try recalcAllFencerStats()
        try recomputeEloFromMatchesUsingInitialBaseline()
    }

    private func incrementDQ(for name: String) throws {
        let row = fencers.filter(f_name == name)
        try db.run(row.update(f_disqualifications += 1))
    }

    private func updateFencerAfterMatch(name: String, scored: Int, received: Int, penalties: Int) throws {
        let row = fencers.filter(f_name == name)
        try db.run(row.update(
            f_matchesPlayed += 1,
            f_scoreFor += scored,
            f_scoreAgainst += received,
            f_penalties += penalties
        ))
    }

    func recalcAllFencerStats() throws {
        try db.run(fencers.update(
            f_matchesPlayed <- 0,
            f_scoreFor <- 0,
            f_scoreAgainst <- 0,
            f_penalties <- 0,
            f_disqualifications <- 0
        ))
        for m in try getAllMatches() {
            // Blue side aggregates
            try updateFencerAfterMatch(name: m.blue.fencer, scored: m.blue.score, received: m.red.score, penalties: m.blue.penalties)
            // Red side aggregates
            try updateFencerAfterMatch(name: m.red.fencer, scored: m.red.score, received: m.blue.score, penalties: m.red.penalties)
            // DQ counts
            switch m.disqualifiedSide {
            case .blue:
                try incrementDQ(for: m.blue.fencer)
            case .red:
                try incrementDQ(for: m.red.fencer)
            case .none:
                break
            }
        }
    }

    private func updateEloAfterMatch(a: String, b: String, scoreA: Int, scoreB: Int, matchResult: MatchResult? = nil) throws {
        guard
            let rowA = try db.pluck(fencers.filter(f_name == a)),
            let rowB = try db.pluck(fencers.filter(f_name == b))
        else { return }

        let currentA = rowA[f_elo]
        let currentB = rowB[f_elo]

        // Use provided result for Elo update (mainly for DQ)
        let (adjustedA, adjustedB): (Int, Int)
        if let result = matchResult {
            switch result {
            case .blueWin: (adjustedA, adjustedB) = (1, 0)
            case .redWin: (adjustedA, adjustedB) = (0, 1)
            case .draw: (adjustedA, adjustedB) = (1, 1)
            }
        } else {
            (adjustedA, adjustedB) = (scoreA, scoreB)
        }

        let (newA, newB) = EloCalculator.update(ratingA: currentA, ratingB: currentB, scoreA: adjustedA, scoreB: adjustedB)

        try db.run(fencers.filter(f_name == a).update(f_elo <- newA))
        try db.run(fencers.filter(f_name == b).update(f_elo <- newB))
    }

    // MARK: - Derived

    func pointsByFencer() throws -> [String: Int] {
        var points: [String: Int] = [:]
        for m in try getAllMatches() {
            switch m.result {
            case .blueWin:
                points[m.blue.fencer, default: 0] += 3
                points[m.red.fencer, default: 0] += 0
            case .redWin:
                points[m.blue.fencer, default: 0] += 0
                points[m.red.fencer, default: 0] += 3
            case .draw:
                points[m.blue.fencer, default: 0] += 1
                points[m.red.fencer, default: 0] += 1
            }
        }
        return points
    }

    // Returns "a" if first argument beat second, else "b", nil if draw or no match.
    // Arguments are names; we use Blue/Red orientation directly.
    func headToHeadWinner(a: String, b: String) throws -> String? {
        // Find the match by unordered pair
        let (pf, ps) = a < b ? (a, b) : (b, a)
        let q = matches.filter(m_pairFirst == pf && m_pairSecond == ps)
        guard let row = try db.pluck(q) else { return nil }
        let blueName = row[m_blueFencer]
        let redName = row[m_redFencer]
        let result = MatchResult(rawValue: row[m_result]) ?? .draw

        // Translate to caller's perspective (a/b)
        switch result {
        case .blueWin:
            return a == blueName ? "a" : "b"
        case .redWin:
            return a == redName ? "a" : "b"
        case .draw:
            return nil
        }
    }

    func leaderboard() throws -> [LeaderboardRow] {
        let f = try getFencers()
        let pts = try pointsByFencer()

        var rows = f.map { ff in
            LeaderboardRow(
                name: ff.name,
                elo: ff.elo,
                points: pts[ff.name, default: 0],
                scoreDifferential: ff.scoreDifferential,
                penalties: ff.penalties,
                matchesPlayed: ff.matchesPlayed,
                disqualifications: ff.disqualificationCount,
                terminated: ff.terminated
            )
        }

        // Sort with tie-breakers:
        // 1) points desc
        // 2) score differential desc
        // 3) disqualifications asc (fewer DQs rank higher)
        // 4) penalties asc (fewer penalties rank higher)
        // 5) head-to-head winner
        // 6) name as stable fallback
        rows.sort { a, b in
            if a.points != b.points { return a.points > b.points }
            if a.scoreDifferential != b.scoreDifferential { return a.scoreDifferential > b.scoreDifferential }
            if a.disqualifications != b.disqualifications { return a.disqualifications < b.disqualifications }
            if a.penalties != b.penalties { return a.penalties < b.penalties }
            if let winner = try? self.headToHeadWinner(a: a.name, b: b.name) {
                if winner == "a" { return true }
                if winner == "b" { return false }
            }
            return a.name < b.name
        }

        return rows
    }
}
