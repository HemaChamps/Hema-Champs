import Testing
@testable import Hema_Champs

@Suite("CSV Exporter")
struct CSVExporterTests {

    @Test("Leaderboard ranks maintain ties")
    func ranksWithTies() throws {
        let rows: [LeaderboardRow] = [
            .init(name: "A", elo: 1600, points: 3, touchDifferential: 5, penalties: 0, matchesPlayed: 1),
            .init(name: "B", elo: 1500, points: 3, touchDifferential: 5, penalties: 0, matchesPlayed: 1),
            .init(name: "C", elo: 1500, points: 3, touchDifferential: 5, penalties: 0, matchesPlayed: 1),
            .init(name: "D", elo: 1400, points: 0, touchDifferential: -2, penalties: 0, matchesPlayed: 1),
        ]
        let data = CSVExporter.leaderboardCSV(rows)
        let s = String(decoding: data, as: UTF8.self)
        let lines = s.split(separator: "\n").map(String.init)
        // header + 4 rows
        #expect(lines.count == 5)
        // Ranks should be 1,2,2,4 (since B and C tie)
        let ranks = lines.dropFirst().map { $0.split(separator: ",").first.map(String.init) ?? "" }
        #expect(ranks == ["1","2","2","4"])
    }
}
