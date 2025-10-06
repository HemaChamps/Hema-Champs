import SwiftUI
import UniformTypeIdentifiers

struct FencerStatsView: View {
    @EnvironmentObject var store: TournamentStore
    @State private var selectedName: String = ""
    @State private var exportPresented = false
    @FocusState private var pickerFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                // Picker with keyboard navigation (arrow up/down)
                Picker("Fencer", selection: $selectedName) {
                    ForEach(store.fencers.map(\.name), id: \.self) { name in
                        Text(name).tag(name)
                    }
                }
                .pickerStyle(.menu)
                .frame(width: 240)
                .focusable(true)
                .focused($pickerFocused)
                .onAppear {
                    syncFromStore()
                    pickerFocused = true
                }
                .onChange(of: store.fencers) { _, _ in
                    // Keep selection valid
                    if !store.fencers.contains(where: { $0.name == selectedName }),
                       let first = store.fencers.first?.name {
                        selectedName = first
                        store.selectedFencerName = first
                    }
                }
                .onChange(of: selectedName) { _, newValue in
                    store.selectedFencerName = newValue
                }
                .onChange(of: store.selectedFencerName) { _, _ in
                    syncFromStore()
                }
                .onMoveCommand { direction in
                    guard !store.fencers.isEmpty else { return }
                    let names = store.fencers.map(\.name)
                    guard let idx = names.firstIndex(of: selectedName) else { return }
                    switch direction {
                    case .down:
                        let new = names[min(idx + 1, names.count - 1)]
                        selectedName = new
                        store.selectedFencerName = new
                    case .up:
                        let new = names[max(idx - 1, 0)]
                        selectedName = new
                        store.selectedFencerName = new
                    default:
                        break
                    }
                }

                Spacer()

                if selectedFencer != nil {
                    Button("Export CSV") {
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
                    TableColumn("Opponent") { m in Text(opponentName(in: m)) }
                    TableColumn("Result") { m in Text(resultText(for: m)) }.width(80)
                    TableColumn("Score") { m in Text(scoreText(for: m)) }.width(80)
                    TableColumn("Penalties") { m in Text(penaltyText(for: m)) }.width(100)
                }
                .frame(minHeight: 260)
            }
        }
        .padding(.horizontal)
    }

    private func syncFromStore() {
        if let target = store.selectedFencerName, target != selectedName {
            selectedName = target
        } else if selectedName.isEmpty, let first = store.fencers.first?.name {
            selectedName = first
            store.selectedFencerName = first
        }
    }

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
        guard !selectedName.isEmpty else { return [] }
        return store.matches.filter { $0.fencerA == selectedName || $0.fencerB == selectedName }
    }

    private var pointsForSelected: Int {
        matchesForSelected.reduce(0) { acc, m in
            let aIsSel = m.fencerA == selectedName
            if m.scoreA == m.scoreB { return acc + 1 }
            let didWin = aIsSel ? (m.scoreA > m.scoreB) : (m.scoreB > m.scoreA)
            return acc + (didWin ? 3 : 0)
        }
    }

    private func opponentName(in m: MatchRecord) -> String {
        m.fencerA == selectedName ? m.fencerB : m.fencerA
    }

    private func resultText(for m: MatchRecord) -> String {
        if m.scoreA == m.scoreB { return "D" }
        let aIsSel = m.fencerA == selectedName
        let didWin = aIsSel ? (m.scoreA > m.scoreB) : (m.scoreB > m.scoreA)
        return didWin ? "W" : "L"
    }

    private func scoreText(for m: MatchRecord) -> String {
        let left = m.fencerA == selectedName ? m.scoreA : m.scoreB
        let right = m.fencerA == selectedName ? m.scoreB : m.scoreA
        return "\(left)-\(right)"
    }

    private func penaltyText(for m: MatchRecord) -> String {
        let p = m.fencerA == selectedName ? m.penaltiesA : m.penaltiesB
        return "\(p)"
    }
}
