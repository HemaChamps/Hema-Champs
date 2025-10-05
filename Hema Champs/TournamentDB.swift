import Foundation
import SQLite

final class TournamentDB {

    private let db: Connection

    // Tables
    private let fencers = Table("fencers")
    private let matches = Table("matches")

    // Fencer columns
    private let f_name = Expression<String>("name")
    private let f_elo = Expression<Int>("elo")
    private let f_matchesPlayed = Expression<Int>("matches_played")
    private let f_penalties = Expression<Int>("penalties")
    private let f_scoreFor = Expression<Int>("score_for")
    private let f_scoreAgainst = Expression<Int>("score_against")

    // Match columns
    private let m_fencerA = Expression<String>("fencer_a")
    private let m_fencerB = Expression<String>("fencer_b")
    private let m_scoreA = Expression<Int>("score_a")
    private let m_scoreB = Expression<Int>("score_b")
    private let m_penaltiesA = Expression<Int>("penalties_a")
    private let m_penaltiesB = Expression<Int>("penalties_b")

    init(path: String) throws {
        db = try Connection(path)
        try createSchema()
    }

    private func createSchema() throws {
        // Fencers
        try db.run(fencers.create(ifNotExists: true) { t in
            t.column(f_name, primaryKey: true)
            t.column(f_elo)
            t.column(f_matchesPlayed, defaultValue: 0)
            t.column(f_penalties, defaultValue: 0)
            t.column(f_scoreFor, defaultValue: 0)
            t.column(f_scoreAgainst, defaultValue: 0)
        })

        // Matches
        try db.run(matches.create(ifNotExists: true) { m in
            m.column(m_fencerA)
            m.column(m_fencerB)
            m.column(m_scoreA)
            m.column(m_scoreB)
            m.column(m_penaltiesA, defaultValue: 0)
            m.column(m_penaltiesB, defaultValue: 0)
            m.primaryKey(m_fencerA, m_fencerB)
            m.foreignKey(m_fencerA, references: fencers, f_name, delete: .cascade)
            m.foreignKey(m_fencerB, references: fencers, f_name, delete: .cascade)
            m.check(m_fencerA != m_fencerB)
            m.check(m_fencerA < m_fencerB)
        })
    }

    // MARK: - Fencers

    func addFencer(name: String, elo: Int) throws {
        let insert = fencers.insert(
            f_name <- name,
            f_elo <- elo
        )
        try db.run(insert)
    }

    func setElo(name: String, elo: Int) throws {
        let row = fencers.filter(f_name == name)
        try db.run(row.update(f_elo <- elo))
    }

    func getFencers() throws -> [Fencer] {
        try db.prepare(fencers).map { row in
            Fencer(
                name: row[f_name],
                elo: row[f_elo],
                matchesPlayed: row[f_matchesPlayed],
                scoreFor: row[f_scoreFor],
                scoreAgainst: row[f_scoreAgainst],
                penalties: row[f_penalties]
            )
        }
    }

    // MARK: - Matches

    func getAllMatches() throws -> [MatchRecord] {
        try db.prepare(matches).map { row in
            MatchRecord(
                fencerA: row[m_fencerA],
                fencerB: row[m_fencerB],
                scoreA: row[m_scoreA],
                scoreB: row[m_scoreB],
                penaltiesA: row[m_penaltiesA],
                penaltiesB: row[m_penaltiesB]
            )
        }
    }

    func hasMatchBetween(_ a: String, _ b: String) throws -> Bool {
        let (fa, fb) = a < b ? (a, b) : (b, a)
        let q = matches.filter(m_fencerA == fa && m_fencerB == fb)
        return try db.pluck(q) != nil
    }

    func recordMatch(a: String, b: String, scoreA: Int, scoreB: Int, penaltiesA: Int = 0, penaltiesB: Int = 0) throws {
        // Enforce ordering to match PK for the matches table only
        let (fa, fb, sa, sb, pa, pb) = a < b
            ? (a, b, scoreA, scoreB, penaltiesA, penaltiesB)
            : (b, a, scoreB, scoreA, penaltiesB, penaltiesA)

        let insert = matches.insert(
            m_fencerA <- fa,
            m_fencerB <- fb,
            m_scoreA <- sa,
            m_scoreB <- sb,
            m_penaltiesA <- pa,
            m_penaltiesB <- pb
        )
        try db.run(insert)

        // Update fencer aggregates using the original names with their original scores
        try updateFencerAfterMatch(name: a, scored: scoreA, received: scoreB, penalties: penaltiesA)
        try updateFencerAfterMatch(name: b, scored: scoreB, received: scoreA, penalties: penaltiesB)

        // Update Elo (draw = 1/3) using higher volatility (K=48)
        try updateEloAfterMatch(a: a, b: b, scoreA: scoreA, scoreB: scoreB, kFactor: 48.0)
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

    // Rebuild all fencer aggregates from the matches table (idempotent and safe to run on load)
    func recalcAllFencerStats() throws {
        // Reset all aggregates
        try db.run(fencers.update(
            f_matchesPlayed <- 0,
            f_scoreFor <- 0,
            f_scoreAgainst <- 0,
            f_penalties <- 0
        ))
        // Replay every match
        for m in try getAllMatches() {
            try updateFencerAfterMatch(name: m.fencerA, scored: m.scoreA, received: m.scoreB, penalties: m.penaltiesA)
            try updateFencerAfterMatch(name: m.fencerB, scored: m.scoreB, received: m.scoreA, penalties: m.penaltiesB)
        }
    }

    private func updateEloAfterMatch(a: String, b: String, scoreA: Int, scoreB: Int, kFactor: Double = 48.0) throws {
        guard
            let rowA = try db.pluck(fencers.filter(f_name == a)),
            let rowB = try db.pluck(fencers.filter(f_name == b))
        else { return }

        // Read current ratings
        let eloA = rowA[f_elo]
        let eloB = rowB[f_elo]

        // Compute in Double
        var ratingA = Double(eloA)
        var ratingB = Double(eloB)

        // Expected scores
        let expectedA = 1.0 / (1.0 + pow(10.0, (ratingB - ratingA) / 400.0))
        let expectedB = 1.0 - expectedA

        // Actual results (draw = 1/3)
        let resultA: Double
        let resultB: Double
        if scoreA > scoreB {
            resultA = 1.0;  resultB = 0.0
        } else if scoreA < scoreB {
            resultA = 0.0;  resultB = 1.0
        } else {
            resultA = 1.0 / 3.0
            resultB = 1.0 / 3.0
        }

        // Update ratings
        ratingA += kFactor * (resultA - expectedA)
        ratingB += kFactor * (resultB - expectedB)

        // Round to nearest integer and clamp to positive
        let intA = max(1, Int(ratingA.rounded()))
        let intB = max(1, Int(ratingB.rounded()))

        try db.run(fencers.filter(f_name == a).update(f_elo <- intA))
        try db.run(fencers.filter(f_name == b).update(f_elo <- intB))
    }

    // MARK: - Derived

    func pointsByFencer() throws -> [String: Int] {
        var points: [String: Int] = [:]
        for m in try getAllMatches() {
            if m.scoreA > m.scoreB {
                points[m.fencerA, default: 0] += 3
                points[m.fencerB, default: 0] += 0
            } else if m.scoreA < m.scoreB {
                points[m.fencerA, default: 0] += 0
                points[m.fencerB, default: 0] += 3
            } else {
                points[m.fencerA, default: 0] += 1
                points[m.fencerB, default: 0] += 1
            }
        }
        return points
    }

    func headToHeadWinner(a: String, b: String) throws -> String? {
        // Returns "a" if a beat b, "b" if b beat a, nil if draw or no match
        let (fa, fb) = a < b ? (a, b) : (b, a)
        let q = matches.filter(m_fencerA == fa && m_fencerB == fb)
        guard let row = try db.pluck(q) else { return nil }
        let sa = row[m_scoreA]
        let sb = row[m_scoreB]
        if sa == sb { return nil }
        let winner = (a < b)
            ? (sa > sb ? a : b)
            : (sa > sb ? b : a)
        return winner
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
                matchesPlayed: ff.matchesPlayed
            )
        }

        // Sort with tie-breakers: points, diff, penalties, head-to-head, then name
        rows.sort { a, b in
            if a.points != b.points { return a.points > b.points }
            if a.scoreDifferential != b.scoreDifferential { return a.scoreDifferential > b.scoreDifferential }
            if a.penalties != b.penalties { return a.penalties < b.penalties }
            // Head-to-head
            if let winner = try? self.headToHeadWinner(a: a.name, b: b.name) {
                if winner == a.name { return true }
                if winner == b.name { return false }
            }
            // Stable fallback
            return a.name < b.name
        }

        return rows
    }
}

