import Foundation

enum EloCalculator {

    /// Updates Elo ratings based on a match result.
    /// - Parameters:
    ///   - ratingA: current Elo of A (Int)
    ///   - ratingB: current Elo of B (Int)
    ///   - scoreA: points/goals of A
    ///   - scoreB: points/goals of B
    ///   - k: K-factor (volatility), default 48
    /// - Returns: (newRatingA, newRatingB), both Int and clamped to >= 1
    static func update(ratingA: Int, ratingB: Int, scoreA: Int, scoreB: Int, k: Int = 48) -> (Int, Int) {
        // Work in Double internally
        let ra = Double(ratingA)
        let rb = Double(ratingB)
        let kf = Double(k)

        // Expected scores
        let expectedA = 1.0 / (1.0 + pow(10.0, (rb - ra) / 400.0))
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
        let newA = ra + kf * (resultA - expectedA)
        let newB = rb + kf * (resultB - expectedB)

        // Round to Int and clamp to positive
        let intA = max(1, Int(newA.rounded()))
        let intB = max(1, Int(newB.rounded()))
        return (intA, intB)
    }
}
