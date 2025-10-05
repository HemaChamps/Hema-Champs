import Foundation

enum EloCalculator {

    /// Updates Elo ratings based on a match result.
    /// - Parameters:
    ///   - ratingA: current Elo of A (Double)
    ///   - ratingB: current Elo of B (Double)
    ///   - scoreA: score of A (positive Int)
    ///   - scoreB: score of B (positive Int)
    /// - Returns: (newRatingA, newRatingB), both clamped to >= 1
    static func update(ratingA: Double, ratingB: Double, scoreA: Int, scoreB: Int) -> (Double, Double) {
        let kf = Double(48)

        // Expected scores
        let expectedA = 1.0 / (1.0 + pow(10.0, (ratingB - ratingA) / 400.0))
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
        let newA = ratingA + kf * (resultA - expectedA)
        let newB = ratingB + kf * (resultB - expectedB)

        // Clamp to positive
        let intA = max(1, newA)
        let intB = max(1, newB)
        return (intA, intB)
    }
}

public let eloFormatter: NumberFormatter = {
    let f = NumberFormatter()
    f.numberStyle = .decimal
    f.allowsFloats = true
    f.minimumFractionDigits = 1
    f.maximumFractionDigits = 1
    f.usesGroupingSeparator = false
    f.minimum = 1
    return f
}()
