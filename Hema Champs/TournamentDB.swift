import Foundation
import SQLite

final class TournamentDB {

    private let db: Connection

    // Tables
    private let fencers = Table("fencers")
    private let matches = Table("matches")

    // Fencer columns
    private let f_name = Expression<String>("name")
    private let f_elo = Expression<Double>("elo")
    private let f_matchesPlayed = Expression<Int>("matches_played")
    private let f_penalties = Expression<Int>("penalties")
    private let f_scoreFor = Expression<Int>("score_for")
    private let f_scoreAgainst = Expression<Int>("score_against")
    private let f_disqualifications = Expression<Int>("disqualifications")

    // Match columns
    private let m_fencerA = Expression<String>("fencer_a")
    private let m_fencerB = Expression<String>("fencer_b")
    private let m_scoreA = Expression<Int>("score_a")
    private let m_scoreB = Expression<Int>("score_b")
    private let m_penaltiesA = Expression<Int>("penalties_a")
    private let m_penaltiesB = Expression<Int>("penalties_b")
    private let m_disqualifiedSide = Expression<Int>("disqualified_side") // 0 none, 1 A, 2 B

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
            t.column(f_disqualifications, defaultValue: 0)
        })

        // Matches
        try db.run(matches.create(ifNotExists: true) { m in
            m.column(m_fencerA)
            m.column(m_fencerB)
            m.column(m_scoreA)
            m.column(m_scoreB)
            m.column(m_penaltiesA, defaultValue: 0)
            m.column(m_penaltiesB, defaultValue: 0)
            m.column(m_disqualifiedSide, defaultValue: 0)
            m.primaryKey(m_fencerA, m_fencerB)
            m.foreignKey(m_fencerA, references: fencers, f_name, delete: .cascade)
            m.foreignKey(m_fencerB, references: fencers, f_name, delete: .cascade)
            m.check(m_fencerA != m_fencerB)
            m.check(m_fencerA < m_fencerB)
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

    func setElo(name: String, elo: Double) throws {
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
                penalties: row[f_penalties],
                disqualificationCount: row[f_disqualifications]
            )
        }
    }

    // MARK: - Matches

    func getAllMatches() throws -> [MatchRecord] {
        try db.prepare(matches).map { row in
            let dq = DisqualifiedSide(rawValue: row[m_disqualifiedSide]) ?? .none
            return MatchRecord(
                fencerA: row[m_fencerA],
                fencerB: row[m_fencerB],
                scoreA: row[m_scoreA],
                scoreB: row[m_scoreB],
                penaltiesA: row[m_penaltiesA],
                penaltiesB: row[m_penaltiesB],
                disqualifiedSide: dq
            )
        }
    }

    func hasMatchBetween(_ a: String, _ b: String) throws -> Bool {
        let (fa, fb) = a < b ? (a, b) : (b, a)
        let q = matches.filter(m_fencerA == fa && m_fencerB == fb)
        return try db.pluck(q) != nil
    }

    func recordMatch(a: String, b: String, scoreA: Int, scoreB: Int, penaltiesA: Int = 0, penaltiesB: Int = 0) throws {
        let (fa, fb, sa, sb, pa, pb) = a < b
            ? (a, b, scoreA, scoreB, penaltiesA, penaltiesB)
            : (b, a, scoreB, scoreA, penaltiesB, penaltiesA)

        let insert = matches.insert(
            m_fencerA <- fa,
            m_fencerB <- fb,
            m_scoreA <- sa,
            m_scoreB <- sb,
            m_penaltiesA <- pa,
            m_penaltiesB <- pb,
            m_disqualifiedSide <- DisqualifiedSide.none.rawValue
        )
        try db.run(insert)

        try updateFencerAfterMatch(name: a, scored: scoreA, received: scoreB, penalties: penaltiesA)
        try updateFencerAfterMatch(name: b, scored: scoreB, received: scoreA, penalties: penaltiesB)

        try updateEloAfterMatch(a: a, b: b, scoreA: scoreA, scoreB: scoreB)
    }

    enum DQSide { case a, b }

    func recordMatchWithDQ(a: String, b: String, scoreA: Int, scoreB: Int, penaltiesA: Int = 0, penaltiesB: Int = 0, dqSide: DQSide) throws {
        // Apply final scores per DQ rule
        let finalA = (dqSide == .a) ? 0 : scoreA
        let finalB = (dqSide == .b) ? 0 : scoreB

        // Storage ordering and DQ mapping
        let (fa, fb, sa, sb, pa, pb, dqRaw): (String, String, Int, Int, Int, Int, Int) = {
            if a < b {
                let raw = (dqSide == .a) ? DisqualifiedSide.a.rawValue : DisqualifiedSide.b.rawValue
                return (a, b, finalA, finalB, penaltiesA, penaltiesB, raw)
            } else {
                let raw = (dqSide == .a) ? DisqualifiedSide.b.rawValue : DisqualifiedSide.a.rawValue
                return (b, a, finalB, finalA, penaltiesB, penaltiesA, raw)
            }
        }()

        let insert = matches.insert(
            m_fencerA <- fa,
            m_fencerB <- fb,
            m_scoreA <- sa,
            m_scoreB <- sb,
            m_penaltiesA <- pa,
            m_penaltiesB <- pb,
            m_disqualifiedSide <- dqRaw
        )
        try db.run(insert)

        // Update aggregates in original orientation
        let (finalOrigA, finalOrigB) = (finalA, finalB)
        try updateFencerAfterMatch(name: a, scored: finalOrigA, received: finalOrigB, penalties: penaltiesA)
        try updateFencerAfterMatch(name: b, scored: finalOrigB, received: finalOrigA, penalties: penaltiesB)

        // Increment DQ on the DQ'd fencer
        let dqName = (dqSide == .a) ? a : b
        try incrementDQ(for: dqName)

        // Update Elo
        var eloA = finalOrigA
        var eloB = finalOrigB
        if eloA == eloB {
            // Force a decisive Elo outcome on DQ
            switch dqSide {
            case .a: eloB = max(eloB, 1)
            case .b: eloA = max(eloA, 1)
            }
        }
        try updateEloAfterMatch(a: a, b: b, scoreA: eloA, scoreB: eloB)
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
            try updateFencerAfterMatch(name: m.fencerA, scored: m.scoreA, received: m.scoreB, penalties: m.penaltiesA)
            try updateFencerAfterMatch(name: m.fencerB, scored: m.scoreB, received: m.scoreA, penalties: m.penaltiesB)
            switch m.disqualifiedSide {
            case .a: try incrementDQ(for: m.fencerA)
            case .b: try incrementDQ(for: m.fencerB)
            case .none: break
            }
        }
    }

    private func updateEloAfterMatch(a: String, b: String, scoreA: Int, scoreB: Int) throws {
        guard
            let rowA = try db.pluck(fencers.filter(f_name == a)),
            let rowB = try db.pluck(fencers.filter(f_name == b))
        else { return }

        let currentA = rowA[f_elo]
        let currentB = rowB[f_elo]

        let (newA, newB) = EloCalculator.update(ratingA: currentA, ratingB: currentB, scoreA: scoreA, scoreB: scoreB)

        try db.run(fencers.filter(f_name == a).update(f_elo <- newA))
        try db.run(fencers.filter(f_name == b).update(f_elo <- newB))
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
                // Equal scores — check DQ to force a loss for the DQ'd fencer.
                switch m.disqualifiedSide {
                case .a:
                    // A was DQ'd: B gets the win
                    points[m.fencerA, default: 0] += 0
                    points[m.fencerB, default: 0] += 3
                case .b:
                    // B was DQ'd: A gets the win
                    points[m.fencerA, default: 0] += 3
                    points[m.fencerB, default: 0] += 0
                case .none:
                    // True draw
                    points[m.fencerA, default: 0] += 1
                    points[m.fencerB, default: 0] += 1
                }
            }
        }
        return points
    }

    // Returns "a" if a beat b, "b" if b beat a, nil if draw or no match
    func headToHeadWinner(a: String, b: String) throws -> String? {
        let (fa, fb) = a < b ? (a, b) : (b, a)
        let q = matches.filter(m_fencerA == fa && m_fencerB == fb)
        guard let row = try db.pluck(q) else { return nil }
        let sa = row[m_scoreA]
        let sb = row[m_scoreB]
        let dqRaw = row[m_disqualifiedSide]
        if sa == sb {
            // Treat DQ at equal scores as a win for the non-DQ'd fencer
            if dqRaw == DisqualifiedSide.a.rawValue {
                return (a < b) ? b : a
            } else if dqRaw == DisqualifiedSide.b.rawValue {
                return (a < b) ? a : b
            } else {
                return nil
            }
        }
        // Non-equal scores: normal winner, but remember storage order
        if a < b {
            return sa > sb ? a : b
        } else {
            return sa > sb ? b : a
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
                disqualifications: ff.disqualificationCount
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
                if winner == a.name { return true }
                if winner == b.name { return false }
            }
            return a.name < b.name
        }

        return rows
    }
}

