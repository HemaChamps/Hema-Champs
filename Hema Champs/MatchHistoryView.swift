import SwiftUI
import UniformTypeIdentifiers

struct MatchHistoryView: View {
    @EnvironmentObject var store: TournamentStore
    @State private var exportPresented = false

    // Row hover/flash state
    @State private var hoveredID: MatchRecord.ID?
    @State private var flashID: MatchRecord.ID?

    // Defer navigation to avoid publishing during a render pass
    @State private var pendingGoToName: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Spacer()
                Button("📝 Export Results 📝") {
                    exportPresented = true
                }
                .buttonStyle(HoverTintButtonStyle(baseColor: Color(red: 0.10, green: 0.10, blue: 0.30),
                                                  hoverColor: .blue))
                .fileExporter(
                    isPresented: $exportPresented,
                    document: DataDocument(data: CSVExporter.matchesCSV(store.matches)),
                    contentType: .commaSeparatedText,
                    defaultFilename: "matches.csv"
                ) { _ in }
            }

            if store.matches.isEmpty {
                Text("No matches recorded yet.").foregroundStyle(.secondary)
            } else {
                Table(store.matches) {
                    TableColumn("🤺") { m in
                        Text(m.blue.fencer)
                            .fontDesign(.monospaced)
                            .foregroundStyle(.blue)
                            .hoverableTableRow(
                                id: m.id,
                                hoveredID: $hoveredID,
                                flashID: $flashID,
                                onDoubleClick: { goToStats(for: m.blue.fencer) }
                            )
                    }
                    TableColumn("🗡️") { m in
                        Text("\(m.blue.score)")
                            .monospacedDigit()
                            .hoverableTableRow(
                                id: m.id,
                                hoveredID: $hoveredID,
                                flashID: $flashID,
                                onDoubleClick: { goToStats(for: m.blue.fencer) }
                            )
                    }.width(60)
                    TableColumn("⚠️") { m in
                        Text("\(m.blue.penalties)")
                            .monospacedDigit()
                            .hoverableTableRow(
                                id: m.id,
                                hoveredID: $hoveredID,
                                flashID: $flashID,
                                onDoubleClick: { goToStats(for: m.blue.fencer) }
                            )
                    }.width(60)
                    TableColumn("⚖️") { m in
                        Text(m.outcomeLabel(perspective: m.blue.fencer))
                            .monospacedDigit()
                            .hoverableTableRow(
                                id: m.id,
                                hoveredID: $hoveredID,
                                flashID: $flashID,
                                onDoubleClick: { goToStats(for: m.blue.fencer) }
                            )
                    }.width(40)
                    TableColumn("🚫") { m in
                        Text(m.disqualifiedSide.label)
                            .foregroundStyle(.secondary)
                            .hoverableTableRow(
                                id: m.id,
                                hoveredID: $hoveredID,
                                flashID: $flashID,
                                onDoubleClick: { /* noop */ }
                            )
                    }.width(80)
                    TableColumn("🤺") { m in
                        Text(m.red.fencer)
                            .fontDesign(.monospaced)
                            .foregroundStyle(.red)
                            .hoverableTableRow(
                                id: m.id,
                                hoveredID: $hoveredID,
                                flashID: $flashID,
                                onDoubleClick: { goToStats(for: m.red.fencer) }
                            )
                    }
                    TableColumn("🗡️") { m in
                        Text("\(m.red.score)")
                            .monospacedDigit()
                            .hoverableTableRow(
                                id: m.id,
                                hoveredID: $hoveredID,
                                flashID: $flashID,
                                onDoubleClick: { goToStats(for: m.red.fencer) }
                            )
                    }.width(60)
                    TableColumn("⚠️") { m in
                        Text("\(m.red.penalties)")
                            .monospacedDigit()
                            .hoverableTableRow(
                                id: m.id,
                                hoveredID: $hoveredID,
                                flashID: $flashID,
                                onDoubleClick: { goToStats(for: m.red.fencer) }
                            )
                    }.width(60)
                    TableColumn("⚖️") { m in
                        Text(m.outcomeLabel(perspective: m.red.fencer))
                            .monospacedDigit()
                            .hoverableTableRow(
                                id: m.id,
                                hoveredID: $hoveredID,
                                flashID: $flashID,
                                onDoubleClick: { goToStats(for: m.red.fencer) }
                            )
                    }.width(40)
                    TableColumn("🔙") { m in
                        let blue = m.blue.fencer
                        let red = m.red.fencer
                        let busy = store.busyNames
                        let alreadyOngoingPair = store.ongoing.contains { ($0.blueName == blue && $0.redName == red) || ($0.blueName == red && $0.redName == blue) }
                        let isLast = store.matches.last?.id == m.id
                        let canRollback = isLast && !busy.contains(blue) && !busy.contains(red) && !alreadyOngoingPair
                        HStack {
                            Spacer()
                            if canRollback {
                                Button("↩️") {
                                    Task { await store.rollback(match: m) }
                                }
                            }
                        }
                    }.width(110)
                }
                .frame(minHeight: 260)
            }
        }
        .padding(.horizontal)
        // Mirror the intent to the store, deferred to the next run loop.
        .onChange(of: pendingGoToName) { _, newValue in
            guard let name = newValue else { return }
            Task { @MainActor in
                store.selectedFencerName = name
                store.selectedTab = .stats
                pendingGoToName = nil
            }
        }
    }

    // Only set local state from row interactions
    private func goToStats(for name: String) {
        pendingGoToName = name
    }
}
