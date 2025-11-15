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
    @State private var confirmTerminatePresented = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                if store.fencers.isEmpty {
                    Text("No fencers").foregroundStyle(.secondary)
                } else if isSelectionValid {
                    Picker("🤺", selection: $selectedName) {
                        ForEach(store.fencers.map(\.name), id: \.self) { name in
                            Text(name).fontDesign(.monospaced).tag(name)
                        }
                    }
                    .pickerStyle(.menu)
                    .frame(width: 240)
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
                            // Defer to next runloop tick to avoid mutating during render
                            DispatchQueue.main.async {
                                store.selectedFencerName = newValue
                            }
                        }
                    }
                    .onChange(of: store.selectedFencerName) { _, _ in
                        // Adopt external selection, but avoid mutating during render passes
                        DispatchQueue.main.async {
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
                                
                if let f = selectedFencer {
                    if !f.terminated {
                        Button(role: .destructive) {
                            confirmTerminatePresented = true
                        } label: {
                            Text("💀 Terminate 💀")
                        }
                        .buttonStyle(HoverTintButtonStyle(baseColor: Color(red: 0.05, green: 0.05, blue: 0.05),
                                                          hoverColor: .gray))
                        .confirmationDialog(
                            "Terminate Fencer \(f.name)?",
                            isPresented: $confirmTerminatePresented,
                            titleVisibility: .visible
                        ) {
                            Button("Terminate", role: .destructive) {
                                Task { await store.terminateFencer(f.name) }
                            }
                            Button("Cancel", role: .cancel) { }
                        } message: {
                            Text("This will permanently mark \(f.name) as terminated. They will not appear in matchmaking suggestions or notifications, but their match history and stats will remain.")
                        }
                    }
                    else {
                        Text("💀 Terminated 💀")
                            .bold()
                            .padding(7)
                            .background(Color(red: 0.05, green: 0.05, blue: 0.05))
                            .foregroundStyle(Color.white)
                            .cornerRadius(5)
                    }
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
                        Text(opponentName(in: m))
                            .fontDesign(.monospaced)
                            .foregroundStyle(opponentColor(in: m))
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
            // Defer publishing to the store to avoid re-entrancy during view updates
            DispatchQueue.main.async {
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
            return (m.blue.fencer == selectedName) ? "Self" : "Other"
        case .red:
            return (m.red.fencer == selectedName) ? "Self" : "Other"
        }
    }

    private func selectOpponent(in m: MatchRecord) {
        let opponent = opponentName(in: m)
        guard !opponent.isEmpty else { return }
        selectedName = opponent
    }
}
