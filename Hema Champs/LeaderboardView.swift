import SwiftUI

struct LeaderboardView: View {
    @EnvironmentObject var store: TournamentStore

    var body: some View {
        VStack(alignment: .leading) {
            Text("Leaderboard").font(.headline)
            Table(store.leaderboard) {
                TableColumn("Rank") { row in
                    Text(rank(for: row))
                        .monospacedDigit()
                }.width(40)
                TableColumn("Name") { row in
                    HStack {
                        statusDot(for: row.name)
                        Text(row.name)
                    }
                }
                TableColumn("Elo") { row in
                    Text("\(Int(row.elo.rounded()))").monospacedDigit()
                }.width(80)
                TableColumn("MP") { row in
                    Text("\(row.matchesPlayed)").monospacedDigit()
                }.width(40)
                TableColumn("Points") { row in
                    Text("\(row.points)").monospacedDigit()
                }.width(60)
                TableColumn("Score ±") { row in
                    Text("\(row.touchDifferential)").monospacedDigit()
                }.width(60)
                TableColumn("Pen") { row in
                    Text("\(row.penalties)").monospacedDigit()
                }.width(40)
            }
            .frame(minHeight: 260)
        }
    }

    private func statusDot(for name: String) -> some View {
        let busy = store.busyNames.contains(name)
        return Circle()
            .fill(busy ? Color.orange : Color.green)
            .frame(width: 8, height: 8)
    }

    private func rank(for row: LeaderboardRow) -> String {
        let rows = store.leaderboard
        var rank = 0
        var lastKey: (Double, Int, Int, Int)? = nil
        for (idx, r) in rows.enumerated() {
            let k = (r.elo, r.points, r.touchDifferential, r.penalties)
            if lastKey == nil || k != lastKey! {
                rank = idx + 1
                lastKey = k
            }
            if r.id == row.id { return "\(rank)" }
        }
        return "-"
    }
}
