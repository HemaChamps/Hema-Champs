import Foundation

enum CSVExporter {
    static func leaderboardCSV(_ rows: [LeaderboardRow]) -> Data {
        var lines: [String] = []
        lines.append("Rank,Name,Elo,Points,Score Differential,Penalties,Matches Played,Disqualifications")
        var rank = 0
        var lastKey: (Int, Int, Int, Int)? = nil // (points, diff, dqs, penalties)

        for (index, r) in rows.enumerated() {
            let key = (r.points, r.scoreDifferential, r.disqualifications, r.penalties)
            if let lk = lastKey, lk == key {
                // same rank as previous
            } else {
                rank = index + 1
                lastKey = key
            }
            lines.append("\(rank),\(escape(r.name)),\(eloFormatter.string(from: NSNumber(value: r.elo)) ?? "1.0"),\(r.points),\(r.scoreDifferential),\(r.penalties),\(r.matchesPlayed),\(r.disqualifications)")
        }
        let csv = lines.joined(separator: "\n")
        return Data(csv.utf8)
    }

    static func matchesCSV(_ matches: [MatchRecord]) -> Data {
        var lines: [String] = []
        lines.append("Fencer Blue,Score Blue,Penalties Blue,Fencer Red,Score Red,Penalties Red,Disqualified Side")
        for m in matches {
            lines.append("\(escape(m.blue.fencer)),\(m.blue.score),\(m.blue.penalties),\(escape(m.red.fencer)),\(m.red.score),\(m.red.penalties),\(m.disqualifiedSide.label)")
        }
        return Data(lines.joined(separator: "\n").utf8)
    }

    private static func escape(_ s: String) -> String {
        if s.contains(",") || s.contains("\"") || s.contains("\n") {
            return "\"\(s.replacingOccurrences(of: "\"", with: "\"\""))\""
        }
        return s
    }
}
