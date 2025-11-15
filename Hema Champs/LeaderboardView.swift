import SwiftUI

struct LeaderboardView: View {
    @EnvironmentObject var store: TournamentStore
    @State private var hoveredID: LeaderboardRow.ID?
    @State private var flashID: LeaderboardRow.ID?

    // Local intent routed via state to avoid publishing during a render pass
    @State private var pendingGoToName: String?

    var body: some View {
        VStack(alignment: .leading) {
            Text("Leaderboard").font(.headline)
            Table(store.leaderboard) {
                TableColumn("🏅") { row in
                    Text(rank(for: row))
                        .monospacedDigit()
                        .hoverableTableRow(
                            id: row.id,
                            hoveredID: $hoveredID,
                            flashID: $flashID,
                            onDoubleClick: { goToStats(for: row) }
                        )
                }.width(30)

                TableColumn("🤺") { row in
                    HStack {
                        statusDot(for: row.name)
                        Text(row.name)
                            .fontDesign(.monospaced)
                            .strikethrough(row.terminated, color: .gray)
                    }
                    .hoverableTableRow(
                        id: row.id,
                        hoveredID: $hoveredID,
                        flashID: $flashID,
                        onDoubleClick: { goToStats(for: row) }
                    )
                }

                TableColumn("⚔️") { row in
                    Text("\(row.matchesPlayed)").monospacedDigit()
                        .hoverableTableRow(
                            id: row.id,
                            hoveredID: $hoveredID,
                            flashID: $flashID,
                            onDoubleClick: { goToStats(for: row) }
                        )
                }.width(30)

                TableColumn("🏆") { row in
                    Text("\(row.points)").monospacedDigit()
                        .hoverableTableRow(
                            id: row.id,
                            hoveredID: $hoveredID,
                            flashID: $flashID,
                            onDoubleClick: { goToStats(for: row) }
                        )
                }.width(30)

                TableColumn("⚖️") { row in
                    Text("\(row.scoreDifferential)").monospacedDigit()
                        .hoverableTableRow(
                            id: row.id,
                            hoveredID: $hoveredID,
                            flashID: $flashID,
                            onDoubleClick: { goToStats(for: row) }
                        )
                }.width(30)

                TableColumn("⚠️") { row in
                    Text("\(row.penalties)").monospacedDigit()
                        .hoverableTableRow(
                            id: row.id,
                            hoveredID: $hoveredID,
                            flashID: $flashID,
                            onDoubleClick: { goToStats(for: row) }
                        )
                }.width(30)

                TableColumn("🚫") { row in
                    Text("\(row.disqualifications)").monospacedDigit()
                        .hoverableTableRow(
                            id: row.id,
                            hoveredID: $hoveredID,
                            flashID: $flashID,
                            onDoubleClick: { goToStats(for: row) }
                        )
                }.width(30)
                
                TableColumn("🪜") { row in
                    Text(NSNumber(value: row.elo), formatter: eloFormatter).monospacedDigit()
                        .hoverableTableRow(
                            id: row.id,
                            hoveredID: $hoveredID,
                            flashID: $flashID,
                            onDoubleClick: { goToStats(for: row) }
                        )
                }.width(60)
            }
            .frame(minHeight: 360)
        }
        // Mirror the intent to the store, deferred to the next run loop.
        .onChange(of: pendingGoToName) { _, newValue in
            guard let name = newValue else { return }
            Task { @MainActor in
                store.selectedFencerName = name
                store.selectedTab = .stats
                // Clear the pending value to avoid repeated triggers
                pendingGoToName = nil
            }
        }
    }

    // Only set local state from row interactions
    private func goToStats(for row: LeaderboardRow) {
        pendingGoToName = row.name
    }

    private func statusDot(for name: String) -> some View {
        let isTerminated = store.fencers.first(where: { $0.name == name })?.terminated == true
        let busy = store.busyNames.contains(name)
        let color: Color = isTerminated ? .gray : (busy ? .orange : .green)
        return Circle()
            .fill(color)
            .frame(width: 8, height: 8)
    }

    private func rank(for row: LeaderboardRow) -> String {
        // Rank consistent with TournamentDB.leaderboard sorting:
        // points desc, scoreDifferential desc, disqualifications asc, penalties asc, then name.
        let rows = store.leaderboard
        var rank = 0
        var lastKey: (Int, Int, Int, Int)? = nil // (points, diff, dqs, penalties)
        for (idx, r) in rows.enumerated() {
            let k = (r.points, r.scoreDifferential, r.disqualifications, r.penalties)
            if lastKey == nil || k != lastKey! {
                rank = idx + 1
                lastKey = k
            }
            if r.id == row.id { return "\(rank)" }
        }
        return "-"
    }
}
