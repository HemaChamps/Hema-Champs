import SwiftUI
import UniformTypeIdentifiers

struct FencerStatsView: View {
    @EnvironmentObject var store: TournamentStore

    @State private var selectedName: String = ""
    @State private var exportPresented = false
    @FocusState private var pickerFocused: Bool
    @State private var isVisible = false
    @State private var hoveredMatchID: MatchRecord.ID?
    @State private var flashMatchID: MatchRecord.ID?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                if store.fencers.isEmpty {
                    Text("No fencers").foregroundStyle(.secondary)
                } else if isSelectionValid {
                    Picker("🤺", selection: $selectedName) {
                        ForEach(store.fencers.map(\.name), id: \.self) { name in
                            Text(name).tag(name)
                        }
                    }
                    .pickerStyle(.menu)
                    .frame(width: 240)
                    .focusable(true)
                    .focused($pickerFocused)
                    .onAppear {
                        isVisible = true
                        initializeSelectionIfNeeded()
                        pickerFocused = true
                    }
                    .onDisappear { isVisible = false }
                    .onChange(of: store.fencers) { _, _ in
                        // Keep local selection valid; do not publish to store here
                        if !isSelectionValid {
                            initializeSelectionIfNeeded()
                        }
                    }
                    .onChange(of: selectedName) { _, newValue in
                        // Mirror local selection back to the store only when visible
                        guard isVisible, !newValue.isEmpty else { return }
                        if store.selectedFencerName != newValue {
                            Task { @MainActor in
                                store.selectedFencerName = newValue
                            }
                        }
                    }
                    .onChange(of: store.selectedFencerName) { _, _ in
                        // Adopt external selection, but avoid mutating during render passes
                        Task { @MainActor in
                            syncFromStore()
                        }
                    }
                    .onMoveCommand { direction in
                        let names = store.fencers.map(\.name)
                        guard let idx = names.firstIndex(of: selectedName) else { return }
                        switch direction {
                        case .down: selectedName = names[min(idx + 1, names.count - 1)]
                        case .up:   selectedName = names[max(idx - 1, 0)]
                        default: break
                        }
                    }
                } else {
                    // If we have fencers but no valid selection yet, show a lightweight placeholder.
                    ProgressView().frame(width: 240)
                        .task { initializeSelectionIfNeeded() }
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
                        defaultFilename: "\(selectedName)_matches.csv"
                    ) { _ in }
                }
            }

            if let f = selectedFencer {
                HStack(spacing: 16) {
                    stat("⚔️", "\(f.matchesPlayed)")
                    stat("🏆", "\(pointsForSelected)")
                    stat("⚖️", "\(f.scoreDifferential)")
                    stat("⚠️", "\(f.penalties)")
                    stat("🚫", "\(f.disqualificationCount)")
                    stat("🪜", eloFormatter.string(from: NSNumber(value: f.elo)) ?? "1.0")
                }
            }

            Divider()

            if matchesForSelected.isEmpty {
                Text("No matches for this fencer yet.").foregroundStyle(.secondary)
            } else {
                Table(matchesForSelected) {
                    TableColumn("🤺") { m in
                        Text(opponentName(in: m)).foregroundStyle(opponentColor(in: m))
                            .hoverableTableRow(
                                id: m.id,
                                hoveredID: $hoveredMatchID,
                                flashID: $flashMatchID,
                                onDoubleClick: { selectOpponent(in: m) }
                            )
                    }
                    TableColumn("⚖️") { m in
                        Text(resultText(for: m))
                            .monospacedDigit()
                            .hoverableTableRow(
                                id: m.id,
                                hoveredID: $hoveredMatchID,
                                flashID: $flashMatchID,
                                onDoubleClick: { selectOpponent(in: m) }
                            )
                    }.width(80)
                    TableColumn("⚔️") { m in
                        Text(scoreText(for: m))
                            .monospacedDigit()
                            .hoverableTableRow(
                                id: m.id,
                                hoveredID: $hoveredMatchID,
                                flashID: $flashMatchID,
                                onDoubleClick: { selectOpponent(in: m) }
                            )
                    }.width(80)
                    TableColumn("⚠️") { m in
                        Text(penaltyText(for: m))
                            .monospacedDigit()
                            .hoverableTableRow(
                                id: m.id,
                                hoveredID: $hoveredMatchID,
                                flashID: $flashMatchID,
                                onDoubleClick: { selectOpponent(in: m) }
                            )
                    }.width(100)
                    TableColumn("🚫") { m in
                        Text(dqLabel(for: m))
                            .foregroundStyle(.secondary)
                            .hoverableTableRow(
                                id: m.id,
                                hoveredID: $hoveredMatchID,
                                flashID: $flashMatchID,
                                onDoubleClick: { selectOpponent(in: m) }
                            )
                    }.width(60)
                }
                .frame(minHeight: 260)
            }
        }
        .padding(.horizontal)
        // Initial sync when the entire view appears (outside of the Picker)
        .onAppear {
            initializeSelectionIfNeeded()
        }
    }

    // MARK: - Selection management

    private var isSelectionValid: Bool {
        !selectedName.isEmpty && store.fencers.contains(where: { $0.name == selectedName })
    }

    private func initializeSelectionIfNeeded() {
        // Prefer the store's selection if it's valid; otherwise pick the first fencer
        guard !isSelectionValid else { return }
        if let target = store.selectedFencerName,
           store.fencers.contains(where: { $0.name == target }) {
            selectedName = target
        } else if let first = store.fencers.first?.name {
            selectedName = first
            // Optionally mirror to the store, but defer to avoid re-entrancy during view updates
            Task { @MainActor in
                if store.selectedFencerName != first {
                    store.selectedFencerName = first
                }
            }
        } else {
            selectedName = ""
        }
    }

    private func syncFromStore() {
        if let target = store.selectedFencerName,
           store.fencers.contains(where: { $0.name == target }) {
            if selectedName != target {
                selectedName = target
            }
        } else if let first = store.fencers.first?.name {
            if selectedName != first {
                selectedName = first
            }
        } else {
            selectedName = ""
        }
    }

    // MARK: - UI helpers

    private func stat(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).foregroundStyle(.secondary)
            Text(value).monospacedDigit()
        }
    }

    private var selectedFencer: Fencer? {
        store.fencers.first(where: { $0.name == selectedName })
    }

    private var matchesForSelected: [MatchRecord] {
        guard isSelectionValid else { return [] }
        return store.matches.filter { $0.blue.fencer == selectedName || $0.red.fencer == selectedName }
    }

    private var pointsForSelected: Int {
        matchesForSelected.reduce(0) { acc, m in
            switch m.outcome(perspective: selectedName) {
            case .win: return acc + 3
            case .draw: return acc + 1
            case .loss: return acc
            }
        }
    }

    private func opponentName(in m: MatchRecord) -> String {
        m.blue.fencer == selectedName ? m.red.fencer : m.blue.fencer
    }
    
    private func opponentColor(in m: MatchRecord) -> Color {
        m.blue.fencer == selectedName ? .red : .blue
    }

    private func resultText(for m: MatchRecord) -> String {
        m.outcomeLabel(perspective: selectedName)
    }

    private func scoreText(for m: MatchRecord) -> String {
        let left = (m.blue.fencer == selectedName) ? m.blue.score : m.red.score
        let right = (m.blue.fencer == selectedName) ? m.red.score : m.blue.score
        return "\(left)-\(right)"
    }

    private func penaltyText(for m: MatchRecord) -> String {
        let p = (m.blue.fencer == selectedName) ? m.blue.penalties : m.red.penalties
        return "\(p)"
    }

    private func dqLabel(for m: MatchRecord) -> String {
        switch m.disqualifiedSide {
        case .none:
            return ""
        case .blue:
            // If selected fencer is Blue, then “Self”; otherwise “Other”
            return (m.blue.fencer == selectedName) ? "Self" : "Other"
        case .red:
            // If selected fencer is Red, then “Self”; otherwise “Other”
            return (m.red.fencer == selectedName) ? "Self" : "Other"
        }
    }

    private func selectOpponent(in m: MatchRecord) {
        let opponent = opponentName(in: m)
        guard !opponent.isEmpty else { return }
        selectedName = opponent
    }
}
