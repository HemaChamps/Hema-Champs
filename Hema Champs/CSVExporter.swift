import Foundation

enum CSVExporter {
    static func leaderboardCSV(_ rows: [LeaderboardRow]) -> Data {
        var lines: [String] = []
        lines.append("Rank,Name,Elo,Points,Score Differential,Penalties,Matches Played")
        var rank = 0
        var lastKey: (Double, Int, Int, Int)? = nil

        for (index, r) in rows.enumerated() {
            let key = (r.elo, r.points, r.scoreDifferential, r.penalties)
            if let lk = lastKey, lk == key {
                // same rank as previous
            } else {
                rank = index + 1
                lastKey = key
            }
            lines.append("\(rank),\(escape(r.name)),\(formatElo(r.elo)),\(r.points),\(r.scoreDifferential),\(r.penalties),\(r.matchesPlayed)")
        }
        let csv = lines.joined(separator: "\n")
        return Data(csv.utf8)
    }

    static func matchesCSV(_ matches: [MatchRecord]) -> Data {
        var lines: [String] = []
        lines.append("Fencer A,Score A,Penalties A,Fencer B,Score B,Penalties B")
        for m in matches {
            lines.append("\(escape(m.fencerA)),\(m.scoreA),\(m.penaltiesA),\(escape(m.fencerB)),\(m.scoreB),\(m.penaltiesB)")
        }
        return Data(lines.joined(separator: "\n").utf8)
    }

    private static func escape(_ s: String) -> String {
        if s.contains(",") || s.contains("\"") || s.contains("\n") {
            return "\"\(s.replacingOccurrences(of: "\"", with: "\"\""))\""
        }
        return s
    }

    private static func formatElo(_ d: Double) -> String {
        let intVal = max(1, Int(d.rounded()))
        return String(intVal)
    }
}
