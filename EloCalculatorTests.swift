import Testing
@testable import Hema_Champs

@Suite("EloCalculator")
struct EloCalculatorTests {

    @Test("Equal ratings: winner gains, loser loses")
    func equalRatingsWinLoss() {
        let (a1, b1) = EloCalculator.update(ratingA: 1200, ratingB: 1200, scoreA: 3, scoreB: 1, k: 48)
        #expect(a1 > 1200)
        #expect(b1 < 1200)
    }

    @Test("Equal ratings: draw gives small symmetric adjustment (1/3 each)")
    func equalRatingsDraw() {
        let (a1, b1) = EloCalculator.update(ratingA: 1200, ratingB: 1200, scoreA: 2, scoreB: 2, k: 48)
        // With 1/3 draw scoring, both should move slightly toward each other; they remain >= 1 and integers.
        #expect(a1 >= 1 && b1 >= 1)
        // They may not be equal due to rounding; assert closeness to 1200
        #expect(abs(a1 - 1200) <= 1)
        #expect(abs(b1 - 1200) <= 1)
    }

    @Test("Upset: lower-rated winner gains more than expected")
    func upsetWin() {
        let low = 1000
        let high = 1400
        let (lowNew, highNew) = EloCalculator.update(ratingA: low, ratingB: high, scoreA: 5, scoreB: 4, k: 48)
        #expect(lowNew > low)
        #expect(highNew < high)
        // Upset should move lower-rated player by a noticeable margin
        #expect(lowNew - low >= 10)
    }

    @Test("Clamp to positive: ratings never drop below 1")
    func clampPositive() {
        let (a1, b1) = EloCalculator.update(ratingA: 1, ratingB: 3000, scoreA: 0, scoreB: 10, k: 48)
        #expect(a1 >= 1)
        #expect(b1 >= 1)
    }

    @Test("K-factor controls volatility")
    func kFactorEffect() {
        let (aLowK, _) = EloCalculator.update(ratingA: 1200, ratingB: 1200, scoreA: 3, scoreB: 0, k: 16)
        let (aHighK, _) = EloCalculator.update(ratingA: 1200, ratingB: 1200, scoreA: 3, scoreB: 0, k: 64)
        #expect(aHighK - 1200 > aLowK - 1200)
    }
}
