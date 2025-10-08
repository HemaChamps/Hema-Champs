import SwiftUI

struct SuggestionsView: View {
    @EnvironmentObject var store: TournamentStore

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Suggested Pairs").font(.headline)
            if store.suggestedPairs.isEmpty {
                Text("No pairs available").foregroundStyle(.secondary)
            } else {
                ForEach(Array(store.suggestedPairs.prefix(3)).indices, id: \.self) { idx in
                    let pair = store.suggestedPairs[idx]
                    HStack {
                        coloredName(pair.0)
                        Text("vs")
                            .foregroundStyle(.secondary)
                        coloredName(pair.1)
                        Spacer()
                        Button("⚔️ Start Match ⚔️") {
                            store.startMatch(a: pair.0.name, b: pair.1.name)
                        }
                        .buttonStyle(HoverTintButtonStyle(baseColor: Color(red: 0.20, green: 0.20, blue: 0.20),
                                                          hoverColor: .gray))
                    }
                }
            }
        }
    }

    private func coloredName(_ f: Fencer) -> some View {
        // Compare to tournament-wide max matches played
        let maxMP = store.fencers.map { $0.matchesPlayed }.max() ?? 0
        let diff = maxMP - f.matchesPlayed
        let color: Color
        if diff >= 2 {
            color = .teal
        } else if diff == 1 {
            color = .green
        } else {
            color = .primary
        }
        return Text(f.name).foregroundStyle(color)
    }
}

