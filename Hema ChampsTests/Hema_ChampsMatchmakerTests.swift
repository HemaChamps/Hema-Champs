import Testing
@testable import Hema_Champs

@Suite("Matchmaker")
struct MatchmakerTests {

    private func makeFencer(_ name: String, elo: Int, mp: Int = 0) -> Fencer {
        Fencer(name: name, elo: elo, matchesPlayed: mp, scoreFor: 0, scoreAgainst: 0, penalties: 0)
    }

    // Helper to check if a (name1, name2) pair exists in either order
    private func containsPair(_ pairs: [(Fencer, Fencer)], _ a: String, _ b: String) -> Bool {
        pairs.contains { (x, y) in
            (x.name == a && y.name == b) || (x.name == b && y.name == a)
        }
    }

    @Test("Single bucket when < 10 fencers")
    func singleBucket() throws {
        let fs = (1...8).map { makeFencer("F\($0)", elo: 1000 + $0) }
        let buckets = Matchmaker.assignBuckets(fs)
        let unique = Set(buckets.values)
        #expect(unique.count == 1)
    }

    @Test("Suggest up to 3 pairs in single-bucket tournaments")
    func suggestThreeInOneBucket() throws {
        // 8 available fencers, no rematches, same matchesPlayed
        let fs = (1...8).map { makeFencer("F\($0)", elo: 1500 + (9 - $0)) }
        let pairs = Matchmaker.suggestPairs(fencers: fs, playedPairs: [], busy: [])
        #expect(pairs.count == 3)
        // Ensure all pairs are unique and valid
        let names = Set(fs.map(\.name))
        for (a, b) in pairs {
            #expect(a.name != b.name)
            #expect(names.contains(a.name) && names.contains(b.name))
        }
    }

    @Test("Fairness: forbid pairs with matchesPlayed diff > 2")
    func fairnessLimit() throws {
        let a = makeFencer("A", elo: 1600, mp: 0)
        let b = makeFencer("B", elo: 1500, mp: 3) // diff 3
        let c = makeFencer("C", elo: 1550, mp: 0)
        let pairs = Matchmaker.suggestPairs(fencers: [a, b, c], playedPairs: [], busy: [])
        #expect(!containsPair(pairs, "A", "B"))
    }
}

