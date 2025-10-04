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
                        coloredName(pair.0, vs: pair.1)
                        Text("vs")
                            .foregroundStyle(.secondary)
                        coloredName(pair.1, vs: pair.0)
                        Spacer()
                        Button("Start Match") {
                            store.startMatch(a: pair.0.name, b: pair.1.name)
                        }
                    }
                }
            }
        }
    }

    private func coloredName(_ a: Fencer, vs b: Fencer) -> some View {
        // Highlight the fencer who is behind on matches played
        let color: Color
        if a.matchesPlayed < b.matchesPlayed {
            color = .green
        } else if a.matchesPlayed > b.matchesPlayed {
            color = .secondary
        } else {
            color = .primary
        }
        return Text(a.name).foregroundStyle(color)
    }
}
