import Testing
@testable import Hema_Champs

@Suite("TournamentDB stats updates")
struct TournamentDBStatsTests {

    @Test("Touches and matchesPlayed accumulate correctly regardless of name ordering")
    func touchesAccumulate() throws {
        let db = try TournamentDB(path: ":memory:")
        try db.addFencer(name: "zeta", elo: 1500)
        try db.addFencer(name: "alpha", elo: 1500)

        // Record with 'a' > 'b' to force PK reordering internally
        try db.recordMatch(a: "zeta", b: "alpha", scoreA: 5, scoreB: 1, penaltiesA: 2, penaltiesB: 0)

        let fencers = try db.getFencers()
        let z = try #require(fencers.first(where: { $0.name == "zeta" }))
        let a = try #require(fencers.first(where: { $0.name == "alpha" }))

        #expect(z.matchesPlayed == 1)
        #expect(z.touchesFor == 5)
        #expect(z.touchesAgainst == 1)
        #expect(z.penalties == 2)

        #expect(a.matchesPlayed == 1)
        #expect(a.touchesFor == 1)
        #expect(a.touchesAgainst == 5)
        #expect(a.penalties == 0)
    }
}
