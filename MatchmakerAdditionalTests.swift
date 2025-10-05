import Testing
@testable import Hema_Champs

@Suite("Matchmaker: buckets, uniqueness, busy, fairness, rematches")
struct MatchmakerAdditionalTests {

    private func f(_ n: String, _ elo: Int, _ mp: Int = 0) -> Fencer {
        Fencer(name: n, elo: elo, matchesPlayed: mp, scoreFor: 0, scoreAgainst: 0, penalties: 0)
    }

    @Test("Bucket assignment thresholds: <10 => 1 bucket, 10-15 => 2, >15 => 3")
    func bucketThresholds() {
        let fs1 = (1...9).map { f("F\($0)", 1000 + $0) }
        let b1 = Matchmaker.assignBuckets(fs1)
        #expect(Set(b1.values).count == 1)

        let fs2 = (1...12).map { f("G\($0)", 1000 + $0) }
        let b2 = Matchmaker.assignBuckets(fs2)
        #expect(Set(b2.values).count == 2)

        let fs3 = (1...18).map { f("H\($0)", 1000 + $0) }
        let b3 = Matchmaker.assignBuckets(fs3)
        #expect(Set(b3.values).count == 3)
    }

    @Test("Top-3 suggestions contain each fencer at most once")
    func uniqueInTop3() {
        let fs = (1...8).map { f("P\($0)", 1400 + $0) }
        let pairs = Matchmaker.suggestPairs(fencers: fs, playedPairs: [], busy: [])
        let top3 = Array(pairs.prefix(3))
        let allNames = top3.flatMap { [$0.0.name, $0.1.name] }
        let counts = Dictionary(grouping: allNames, by: { $0 }).mapValues(\.count)
        #expect(counts.values.allSatisfy { $0 == 1 })
    }

    @Test("Busy filtering removes busy fencers from suggestions")
    func busyFiltering() {
        let fs = (1...6).map { f("Q\($0)", 1300 + $0) }
        let busy: Set<String> = ["Q1", "Q2"]
        let pairs = Matchmaker.suggestPairs(fencers: fs, playedPairs: [], busy: busy)
        #expect(!pairs.contains { busy.contains($0.0.name) || busy.contains($0.1.name) })
    }

    @Test("Fairness: diff in matchesPlayed > 2 excluded")
    func fairnessLimit() {
        let a = f("A", 1600, 0)
        let b = f("B", 1500, 3)
        let c = f("C", 1550, 0)
        let pairs = Matchmaker.suggestPairs(fencers: [a, b, c], playedPairs: [], busy: [])
        let containsAB = pairs.contains { ($0.0.name == "A" && $0.1.name == "B") || ($0.0.name == "B" && $0.1.name == "A") }
        #expect(!containsAB)
    }

    @Test("No rematches: already played pairs excluded")
    func noRematches() {
        let fs = [f("A", 1500), f("B", 1490), f("C", 1480), f("D", 1470)]
        let played: Set<Pair> = [Pair("A", "B")]
        let pairs = Matchmaker.suggestPairs(fencers: fs, playedPairs: played, busy: [])
        let containsAB = pairs.contains { ($0.0.name == "A" && $0.1.name == "B") || ($0.0.name == "B" && $0.1.name == "A") }
        #expect(!containsAB)
    }
}
