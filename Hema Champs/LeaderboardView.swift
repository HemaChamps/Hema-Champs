import SwiftUI

struct LeaderboardView: View {
    @EnvironmentObject var store: TournamentStore
    @State private var hoveredID: LeaderboardRow.ID?
    @State private var flashID: LeaderboardRow.ID?

    var body: some View {
        VStack(alignment: .leading) {
            Text("Leaderboard").font(.headline)
            Table(store.leaderboard) {
                TableColumn("Rank") { row in
                    Text(rank(for: row))
                        .monospacedDigit()
                        .hoverableTableRow(
                            id: row.id,
                            hoveredID: $hoveredID,
                            flashID: $flashID,
                            onDoubleClick: { goToStats(for: row) }
                        )
                }.width(40)

                TableColumn("Name") { row in
                    HStack {
                        statusDot(for: row.name)
                        Text(row.name)
                    }
                    .hoverableTableRow(
                        id: row.id,
                        hoveredID: $hoveredID,
                        flashID: $flashID,
                        onDoubleClick: { goToStats(for: row) }
                    )
                }

                TableColumn("MP") { row in
                    Text("\(row.matchesPlayed)").monospacedDigit()
                        .hoverableTableRow(
                            id: row.id,
                            hoveredID: $hoveredID,
                            flashID: $flashID,
                            onDoubleClick: { goToStats(for: row) }
                        )
                }.width(40)

                TableColumn("Points") { row in
                    Text("\(row.points)").monospacedDigit()
                        .hoverableTableRow(
                            id: row.id,
                            hoveredID: $hoveredID,
                            flashID: $flashID,
                            onDoubleClick: { goToStats(for: row) }
                        )
                }.width(60)

                TableColumn("Score ±") { row in
                    Text("\(row.scoreDifferential)").monospacedDigit()
                        .hoverableTableRow(
                            id: row.id,
                            hoveredID: $hoveredID,
                            flashID: $flashID,
                            onDoubleClick: { goToStats(for: row) }
                        )
                }.width(60)

                TableColumn("Pen") { row in
                    Text("\(row.penalties)").monospacedDigit()
                        .hoverableTableRow(
                            id: row.id,
                            hoveredID: $hoveredID,
                            flashID: $flashID,
                            onDoubleClick: { goToStats(for: row) }
                        )
                }.width(40)

                TableColumn("Elo") { row in
                    Text(NSNumber(value: row.elo), formatter: eloFormatter).monospacedDigit()
                        .hoverableTableRow(
                            id: row.id,
                            hoveredID: $hoveredID,
                            flashID: $flashID,
                            onDoubleClick: { goToStats(for: row) }
                        )
                }.width(80)
            }
            .frame(minHeight: 260)
        }
    }

    private func goToStats(for row: LeaderboardRow) {
        DispatchQueue.main.async {
            store.selectedFencerName = row.name
            store.selectedTab = .stats
        }
    }

    private func statusDot(for name: String) -> some View {
        let busy = store.busyNames.contains(name)
        return Circle()
            .fill(busy ? Color.orange : Color.green)
            .frame(width: 8, height: 8)
    }

    private func rank(for row: LeaderboardRow) -> String {
        // Rank consistent with TournamentDB.leaderboard sorting:
        // points desc, scoreDifferential desc, penalties asc, then name as stable fallback.
        let rows = store.leaderboard
        var rank = 0
        var lastKey: (Int, Int, Int)? = nil // (points, scoreDifferential, penalties)
        for (idx, r) in rows.enumerated() {
            let k = (r.points, r.scoreDifferential, r.penalties)
            if lastKey == nil || k != lastKey! {
                rank = idx + 1
                lastKey = k
            }
            if r.id == row.id { return "\(rank)" }
        }
        return "-"
    }
}
