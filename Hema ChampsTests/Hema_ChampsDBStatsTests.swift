import Testing
@testable import Hema_Champs

@Suite("TournamentDB stats updates")
struct TournamentDBStatsTests {

    @Test("Scorees and matchesPlayed accumulate correctly regardless of name ordering")
    func scoreesAccumulate() throws {
        let db = try TournamentDB(path: ":memory:")
        try db.addFencer(name: "zeta", elo: 1500)
        try db.addFencer(name: "alpha", elo: 1500)

        // Record with 'a' > 'b' to force PK reordering internally
        try db.recordMatch(a: "zeta", b: "alpha", scoreA: 5, scoreB: 1, penaltiesA: 2, penaltiesB: 0)

        let fencers = try db.getFencers()
        let z = try #require(fencers.first(where: { $0.name == "zeta" }))
        let a = try #require(fencers.first(where: { $0.name == "alpha" }))

        #expect(z.matchesPlayed == 1)
        #expect(z.scoreFor == 5)
        #expect(z.scoreAgainst == 1)
        #expect(z.penalties == 2)

        #expect(a.matchesPlayed == 1)
        #expect(a.scoreFor == 1)
        #expect(a.scoreAgainst == 5)
        #expect(a.penalties == 0)
    }
}
