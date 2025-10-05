import Foundation

enum RegistrationEloAssigner {

    /// Compute Elo for Advanced and Novice tiers based on existing known Elo values.
    /// Rules:
    /// - If no known: Advanced=1100, Novice=900
    /// - If one known: Advanced=base+100, Novice=max(1, base-100)
    /// - If multiple:
    ///   - Sort ascending
    ///   - If even count: lower = first half, upper = second half
    ///   - If odd count: lower = first half (floor), upper = second half (skip median)
    ///   - Advanced = median(upper), Novice = max(1, median(lower or [first]))
    static func assignTierElos(from knownSortedOrUnsorted: [Int]) -> (advanced: Int, novice: Int) {
        let known = knownSortedOrUnsorted.sorted()
        guard !known.isEmpty else { return (1100, 900) }
        if known.count == 1 {
            let base = known[0]
            return (base + 100, max(1, base - 100))
        }

        let n = known.count
        let lower: [Int]
        let upper: [Int]
        if n % 2 == 0 {
            lower = Array(known[0..<(n/2)])
            upper = Array(known[(n/2)..<n])
        } else {
            lower = Array(known[0..<(n/2)])
            upper = Array(known[(n/2 + 1)..<n])
        }

        let adv = median(of: upper)
        let nov = max(1, median(of: lower.isEmpty ? [known.first!] : lower))
        return (adv, nov)
    }

    private static func median(of sortedNonEmpty: [Int]) -> Int {
        precondition(!sortedNonEmpty.isEmpty)
        let m = sortedNonEmpty.count
        if m % 2 == 1 {
            return sortedNonEmpty[m / 2]
        } else {
            let a = sortedNonEmpty[m / 2 - 1]
            let b = sortedNonEmpty[m / 2]
            return Int((Double(a + b) / 2.0).rounded())
        }
    }
}
