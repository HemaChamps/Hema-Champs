import Testing
@testable import Hema_Champs

@Suite("EloCalculator")
struct EloCalculatorTests {

    @Test("Equal ratings: winner gains, loser loses")
    func equalRatingsWinLoss() {
        let (a1, b1) = EloCalculator.update(ratingA: 1200.0, ratingB: 1200.0, scoreA: 3, scoreB: 1)
        #expect(a1 > 1200.0)
        #expect(b1 < 1200.0)
    }

    @Test("Equal ratings: draw gives small symmetric adjustment (1/3 each)")
    func equalRatingsDraw() {
        let (a1, b1) = EloCalculator.update(ratingA: 1200.0, ratingB: 1200.0, scoreA: 2, scoreB: 2)
        // With 1/3 draw scoring, both should move slightly down.
        #expect(a1 < 1200.0 && b1 < 1200.0)
        // But not by much: assert closeness to 1200
        #expect(abs(a1 - 1200.0) <= 10.0)
        #expect(abs(b1 - 1200.0) <= 10.0)
    }

    @Test("Upset: lower-rated winner gains more than expected")
    func upsetWin() {
        let low = 1000.0
        let high = 1400.0
        let (lowNew, highNew) = EloCalculator.update(ratingA: low, ratingB: high, scoreA: 5, scoreB: 4)
        #expect(lowNew > low)
        #expect(highNew < high)
        // Upset should move lower-rated player by a noticeable margin
        #expect(lowNew - low >= 10.0)
    }

    @Test("Clamp to positive: ratings never drop below 1")
    func clampPositive() {
        let (a1, b1) = EloCalculator.update(ratingA: 1.0, ratingB: 3000.0, scoreA: 0, scoreB: 10)
        #expect(a1 >= 1.0)
        #expect(b1 >= 1.0)
    }
}
