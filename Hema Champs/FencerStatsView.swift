import SwiftUI
import UniformTypeIdentifiers

struct FencerStatsView: View {
    @EnvironmentObject var store: TournamentStore

    // Make selection optional so we never bind an invalid value to the Picker
    @State private var selectedName: String? = nil
    @State private var exportPresented = false
    @FocusState private var pickerFocused: Bool

    // Track visibility to avoid publishing during tab transitions
    @State private var isVisible = false

    // Row hover/flash state for the matches table
    @State private var hoveredMatchID: MatchRecord.ID?
    @State private var flashMatchID: MatchRecord.ID?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                // Picker with keyboard navigation (arrow up/down)
                if !store.fencers.isEmpty {
                    Picker("Fencer", selection: $selectedName) {
                        // Optional placeholder to avoid invalid selection warnings
                        Text("Select…").tag(String?.none)
                        ForEach(store.fencers.map(\.name), id: \.self) { name in
                            Text(name).tag(String?(name))
                        }
                    }
                    .pickerStyle(.menu)
                    .frame(width: 240)
                    .focusable(true)
                    .focused($pickerFocused)
                    .onAppear {
                        isVisible = true
                        syncFromStore()
                        pickerFocused = true
                    }
                    .onDisappear {
                        isVisible = false
                    }
                    .onChange(of: store.fencers) { _, _ in
                        // Keep selection valid locally; do not write to the store here.
                        if let sel = selectedName,
                           !store.fencers.contains(where: { $0.name == sel }) {
                            selectedName = store.fencers.first?.name
                        } else if selectedName == nil {
                            selectedName = store.fencers.first?.name
                        }
                    }
                    .onChange(of: selectedName) { _, newValue in
                        // Mirror local selection back to the store only when visible,
                        // deferred to the next run loop to avoid publishing during view updates.
                        guard isVisible, let newValue else { return }
                        if store.selectedFencerName != newValue {
                            Task { @MainActor in
                                store.selectedFencerName = newValue
                            }
                        }
                    }
                    .onChange(of: store.selectedFencerName) { _, _ in
                        // If someone else changes the store's selection, update local state only.
                        syncFromStore()
                    }
                    .onMoveCommand { direction in
                        guard !store.fencers.isEmpty else { return }
                        let names = store.fencers.map(\.name)
                        guard let sel = selectedName,
                              let idx = names.firstIndex(of: sel) else { return }
                        switch direction {
                        case .down:
                            selectedName = names[min(idx + 1, names.count - 1)]
                        case .up:
                            selectedName = names[max(idx - 1, 0)]
                        default:
                            break
                        }
                    }
                } else {
                    Text("No fencers").foregroundStyle(.secondary)
                }

                Spacer()

                if selectedFencer != nil {
                    Button("📝 Export Results 📝") {
                        exportPresented = true
                    }
                    .buttonStyle(HoverTintButtonStyle(baseColor: Color(red: 0.10, green: 0.10, blue: 0.30),
                                                      hoverColor: .blue))
                    .fileExporter(
                        isPresented: $exportPresented,
                        document: DataDocument(data: CSVExporter.matchesCSV(matchesForSelected)),
                        contentType: .commaSeparatedText,
                        defaultFilename: "\(selectedName ?? "fencer")_matches.csv"
                    ) { _ in }
                }
            }

            if let f = selectedFencer {
                HStack(spacing: 16) {
                    stat("Elo", eloFormatter.string(from: NSNumber(value: f.elo)) ?? "1.0")
                    stat("Matches", "\(f.matchesPlayed)")
                    stat("Points", "\(pointsForSelected)")
                    stat("Score ±", "\(f.scoreDifferential)")
                    stat("Penalties", "\(f.penalties)")
                }
            }

            Divider()

            if matchesForSelected.isEmpty {
                Text("No matches for this fencer yet.").foregroundStyle(.secondary)
            } else {
                Table(matchesForSelected) {
                    TableColumn("Opponent") { m in
                        Text(opponentName(in: m))
                            .hoverableTableRow(
                                id: m.id,
                                hoveredID: $hoveredMatchID,
                                flashID: $flashMatchID,
                                onDoubleClick: { selectOpponent(in: m) }
                            )
                    }
                    TableColumn("Result") { m in
                        Text(resultText(for: m))
                            .monospacedDigit()
                            .hoverableTableRow(
                                id: m.id,
                                hoveredID: $hoveredMatchID,
                                flashID: $flashMatchID,
                                onDoubleClick: { selectOpponent(in: m) }
                            )
                    }.width(80)
                    TableColumn("Score") { m in
                        Text(scoreText(for: m))
                            .monospacedDigit()
                            .hoverableTableRow(
                                id: m.id,
                                hoveredID: $hoveredMatchID,
                                flashID: $flashMatchID,
                                onDoubleClick: { selectOpponent(in: m) }
                            )
                    }.width(80)
                    TableColumn("Penalties") { m in
                        Text(penaltyText(for: m))
                            .monospacedDigit()
                            .hoverableTableRow(
                                id: m.id,
                                hoveredID: $hoveredMatchID,
                                flashID: $flashMatchID,
                                onDoubleClick: { selectOpponent(in: m) }
                            )
                    }.width(100)
                }
                .frame(minHeight: 260)
            }
        }
        .padding(.horizontal)
    }

    private func syncFromStore() {
        if let target = store.selectedFencerName,
           store.fencers.contains(where: { $0.name == target }) {
            if selectedName != target {
                selectedName = target
            }
        } else if selectedName == nil || !(store.fencers.contains { $0.name == selectedName }) {
            selectedName = store.fencers.first?.name
        }
    }

    private func stat(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).foregroundStyle(.secondary)
            Text(value).monospacedDigit()
        }
    }

    private var selectedFencer: Fencer? {
        guard let sel = selectedName else { return nil }
        return store.fencers.first(where: { $0.name == sel })
    }

    private var matchesForSelected: [MatchRecord] {
        guard let sel = selectedName, !sel.isEmpty else { return [] }
        return store.matches.filter { $0.fencerA == sel || $0.fencerB == sel }
    }

    private var pointsForSelected: Int {
        matchesForSelected.reduce(0) { acc, m in
            guard let sel = selectedName else { return acc }
            let aIsSel = m.fencerA == sel
            if m.scoreA == m.scoreB { return acc + 1 }
            let didWin = aIsSel ? (m.scoreA > m.scoreB) : (m.scoreB > m.scoreA)
            return acc + (didWin ? 3 : 0)
        }
    }

    private func opponentName(in m: MatchRecord) -> String {
        guard let sel = selectedName else { return "" }
        return m.fencerA == sel ? m.fencerB : m.fencerA
    }

    private func resultText(for m: MatchRecord) -> String {
        guard let sel = selectedName else { return "-" }
        if m.scoreA == m.scoreB { return "D" }
        let aIsSel = m.fencerA == sel
        let didWin = aIsSel ? (m.scoreA > m.scoreB) : (m.scoreB > m.scoreA)
        return didWin ? "W" : "L"
    }

    private func scoreText(for m: MatchRecord) -> String {
        guard let sel = selectedName else { return "-" }
        let left = m.fencerA == sel ? m.scoreA : m.scoreB
        let right = m.fencerA == sel ? m.scoreB : m.scoreA
        return "\(left)-\(right)"
    }

    private func penaltyText(for m: MatchRecord) -> String {
        guard let sel = selectedName else { return "-" }
        let p = m.fencerA == sel ? m.penaltiesA : m.penaltiesB
        return "\(p)"
    }

    // Double-click handler: switch to the opponent
    private func selectOpponent(in m: MatchRecord) {
        let opponent = opponentName(in: m)
        guard !opponent.isEmpty else { return }
        // Update local state; the existing .onChange(of: selectedName) will mirror to store with deferral.
        selectedName = opponent
    }
}

