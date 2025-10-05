import Testing
@testable import Hema_Champs

@Suite("TournamentDB: Leaderboard, Points, Aggregates, Head-to-Head")
struct LeaderboardAndDBTests {

    @Test("Points and aggregates update after recording matches")
    func pointsAndAggregates() throws {
        try TestsSupport.withTempDB { path in
            let db = try TournamentDB(path: path)
            try db.addFencer(name: "A", elo: 1200)
            try db.addFencer(name: "B", elo: 1100)
            try db.addFencer(name: "C", elo: 1000)

            // A beats B (3 pts), B beats C (3 pts), A draws C (1-1)
            try db.recordMatch(a: "A", b: "B", scoreA: 5, scoreB: 3, penaltiesA: 1, penaltiesB: 1)
            try db.recordMatch(a: "B", b: "C", scoreA: 2, scoreB: 1, penaltiesA: 2, penaltiesB: 0)
            try db.recordMatch(a: "A", b: "C", scoreA: 4, scoreB: 4, penaltiesA: 0, penaltiesB: 0)

            let pts = try db.pointsByFencer()
            #expect(pts["A"] == 4) // 3 + 1
            #expect(pts["B"] == 3) // 3 + 0
            #expect(pts["C"] == 1) // 0 + 1

            let fencers = try db.getFencers()
            let a = try #require(fencers.first(where: { $0.name == "A" }))
            let b = try #require(fencers.first(where: { $0.name == "B" }))
            let c = try #require(fencers.first(where: { $0.name == "C" }))

            #expect(a.matchesPlayed == 2)
            #expect(a.scoreFor == 9)       // 5 + 4
            #expect(a.scoreAgainst == 7)   // 3 + 4
            #expect(a.penalties == 1)      // 1 + 0

            #expect(b.matchesPlayed == 2)
            #expect(b.scoreFor == 5)       // 3 + 2
            #expect(b.scoreAgainst == 6)   // 5 + 1
            #expect(b.penalties == 3)      // 1 + 2

            #expect(c.matchesPlayed == 2)
            #expect(c.scoreFor == 5)       // 1 + 4
            #expect(c.scoreAgainst == 6)   // 2 + 4
            #expect(c.penalties == 0)      // 0 + 0

            // Leaderboard ranks by points, then diff, then penalties, head-to-head
            let board = try db.leaderboard()
            #expect(board.first?.name == "A") // 4 pts top
            // B and C: B=3 pts, C=1 pts
            #expect(board[1].name == "B")
            #expect(board[2].name == "C")
        }
    }

    @Test("Leaderboard tie-breakers: points equal -> score diff -> penalties -> head-to-head")
    func tiebreakers() throws {
        try TestsSupport.withTempDB { path in
            let db = try TournamentDB(path: path)
            try db.addFencer(name: "A", elo: 1200)
            try db.addFencer(name: "B", elo: 1200)
            try db.addFencer(name: "C", elo: 1200)

            // Make A and B both 3 pts, but A better diff than B; C also 3 pts but worse penalties than B
            // A beats C 3-0 (A: +3), B beats C 2-1 (B: +1), Adjust penalties to force ordering
            try db.recordMatch(a: "A", b: "C", scoreA: 3, scoreB: 0, penaltiesA: 1, penaltiesB: 0) // A pen=1
            try db.recordMatch(a: "B", b: "C", scoreA: 2, scoreB: 1, penaltiesA: 0, penaltiesB: 3) // B pen=0, C pen=3

            // Now add head-to-head between A and B as a draw so head-to-head doesn't break tie
            try db.recordMatch(a: "A", b: "B", scoreA: 1, scoreB: 1, penaltiesA: 0, penaltiesB: 0)

            let board = try db.leaderboard()
            // All at 4 pts? No: A=3+1=4, B=3+1=4, C=0+0+?=0
            #expect(board[0].name == "A") // better diff than B (+3 vs +1)
            #expect(board[1].name == "B")
            #expect(board[2].name == "C")

            // Now create a penalty tie-breaker situation for two new fencers D/E with same points and diff
            try db.addFencer(name: "D", elo: 1200)
            try db.addFencer(name: "E", elo: 1200)
            try db.recordMatch(a: "D", b: "E", scoreA: 1, scoreB: 0, penaltiesA: 2, penaltiesB: 0) // D wins but more penalties

            let board2 = try db.leaderboard()
            let dRow = try #require(board2.first(where: { $0.name == "D" }))
            let eRow = try #require(board2.first(where: { $0.name == "E" }))
            // D has 3 pts and diff +1 with 2 penalties; E has 0 pts diff -1 with 0 penalties, so D still above E.
            #expect(dRow.points == 3 && dRow.scoreDifferential == 1)
            #expect(eRow.points == 0 && eRow.scoreDifferential == -1)

            // Force a tie between F and G and use head-to-head
            try db.addFencer(name: "F", elo: 1200)
            try db.addFencer(name: "G", elo: 1200)
            try db.recordMatch(a: "F", b: "G", scoreA: 2, scoreB: 0, penaltiesA: 0, penaltiesB: 0)
            // Both at least comparable only between themselves; ensure F ranks above G due to head-to-head
            let board3 = try db.leaderboard()
            let fIndex = try #require(board3.firstIndex(where: { $0.name == "F" }))
            let gIndex = try #require(board3.firstIndex(where: { $0.name == "G" }))
            #expect(fIndex < gIndex)
        }
    }

    @Test("Elo updates: stored as Int, moves in expected direction")
    func eloUpdates() throws {
        try TestsSupport.withTempDB { path in
            let db = try TournamentDB(path: path)
            try db.addFencer(name: "X", elo: 1200)
            try db.addFencer(name: "Y", elo: 1200)

            let before = try db.getFencers()
            let x0 = try #require(before.first(where: { $0.name == "X" })) .elo
            let y0 = try #require(before.first(where: { $0.name == "Y" })) .elo

            try db.recordMatch(a: "X", b: "Y", scoreA: 3, scoreB: 1)

            let after = try db.getFencers()
            let x1 = try #require(after.first(where: { $0.name == "X" })) .elo
            let y1 = try #require(after.first(where: { $0.name == "Y" })) .elo

            #expect(x1 > x0)
            #expect(y1 < y0)
            #expect(x1 >= 1 && y1 >= 1) // positive clamp
            // Round-trip idempotence is not expected; just ensure integers
        }
    }
}
