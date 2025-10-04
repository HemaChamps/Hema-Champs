import Foundation

struct Matchmaker {

    static func assignBuckets(_ fencers: [Fencer]) -> [String: Int] {
        guard !fencers.isEmpty else { return [:] }
        let sorted = fencers.sorted { $0.elo > $1.elo }
        let n = sorted.count
        let numBuckets: Int = (n < 10) ? 1 : (n <= 15 ? 2 : 3)
        let bucketSize = Double(n) / Double(numBuckets)
        var map: [String: Int] = [:]
        for (idx, f) in sorted.enumerated() {
            let bucket = min(Int(Double(idx) / bucketSize), numBuckets - 1)
            map[f.name] = bucket
        }
        return map
    }

    /// Suggest up to top 3 pairs among available fencers.
    /// - Parameters:
    ///   - fencers: all fencers
    ///   - playedPairs: set of already played pairs (unordered)
    ///   - busy: set of names currently in ongoing matches
    static func suggestPairs(fencers: [Fencer], playedPairs: Set<Pair>, busy: Set<String>) -> [(Fencer, Fencer)] {
        let available = fencers.filter { !busy.contains($0.name) }
        guard available.count >= 2 else { return [] }

        let buckets = assignBuckets(available)

        // Sort by least matches played first; tie-break by higher Elo to pair stronger ones earlier
        let sorted = available.sorted {
            if $0.matchesPlayed != $1.matchesPlayed { return $0.matchesPlayed < $1.matchesPlayed }
            return $0.elo > $1.elo
        }

        var cross: [(Fencer, Fencer)] = []
        var same: [(Fencer, Fencer)] = []

        for i in 0..<sorted.count {
            let a = sorted[i]
            for j in (i + 1)..<sorted.count {
                let b = sorted[j]

                // Fairness: matches played diff ≤ 2
                if abs(a.matchesPlayed - b.matchesPlayed) > 2 { continue }

                // No rematches
                if playedPairs.contains(Pair(a.name, b.name)) { continue }

                // Bucket preference
                let isCross = (buckets[a.name] ?? 0) != (buckets[b.name] ?? 0)
                if isCross {
                    cross.append((a, b))
                } else {
                    same.append((a, b))
                }
            }
        }

        // Prefer cross-bucket pairs, but fall back to same-bucket to make up to 3
        var result: [(Fencer, Fencer)] = []
        result.append(contentsOf: cross.prefix(3))
        if result.count < 3 {
            result.append(contentsOf: same.prefix(3 - result.count))
        }
        return result
    }
}
