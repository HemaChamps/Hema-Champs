import Testing
@testable import Hema_Champs

@Suite("Matchmaker")
struct MatchmakerTests {

    private func makeFencer(_ name: String, elo: Double, mp: Int = 0) -> Fencer {
        Fencer(name: name, elo: elo, matchesPlayed: mp, touchesFor: 0, touchesAgainst: 0, penalties: 0)
    }

    @Test("Single bucket when < 10 fencers")
    func singleBucket() throws {
        let fs = (1...8).map { makeFencer("F\($0)", elo: Double(1000 + $0)) }
        let buckets = Matchmaker.assignBuckets(fs)
        let unique = Set(buckets.values)
        #expect(unique.count == 1)
    }

    @Test("Suggest up to 3 pairs in single-bucket tournaments")
    func suggestThreeInOneBucket() throws {
        // 8 available fencers, no rematches, same matchesPlayed
        let fs = (1...8).map { makeFencer("F\($0)", elo: Double(1500 + (9 - $0))) }
        let pairs = Matchmaker.suggestPairs(fencers: fs, playedPairs: [], busy: [])
        #expect(pairs.count == 3)
        // Ensure all pairs are unique and valid
        let names = Set(fs.map(\.name))
        for (a,b) in pairs {
            #expect(a.name != b.name)
            #expect(names.contains(a.name) && names.contains(b.name))
        }
    }

    @Test("Fairness: forbid pairs with matchesPlayed diff > 2")
    func fairnessLimit() throws {
        let a = makeFencer("A", elo: 1600, mp: 0)
        let b = makeFencer("B", elo: 1500, mp: 3) // diff 3
        let c = makeFencer("C", elo: 1550, mp: 0)
        let pairs = Matchmaker.suggestPairs(fencers: [a,b,c], playedPairs: [], busy: [])
        #expect(!pairs.contains(where: { ($0.0.name == "A" && $0.1.name == "B") || ($0.0.name == "B" && $0.1.name == "A") }))
    }
}
