import SwiftUI

struct SuggestionsView: View {
    @EnvironmentObject var store: TournamentStore

    // Track per-suggestion swap state keyed by a stable pair key "name1|name2" (sorted)
    @State private var swappedKeys: Set<String> = []

    var body: some View {
        VStack(alignment: .center, spacing: 8) {
            Text("Suggested Pairs").font(.headline)
            if store.suggestedPairs.isEmpty {
                Text("No pairs available").foregroundStyle(.secondary)
            } else {
                let pairs = Array(store.suggestedPairs.prefix(3))
                ForEach(pairs.indices, id: \.self) { idx in
                    let pair = pairs[idx]
                    // Stable key independent of ordering for tracking swap toggle
                    let key = suggestionKey(pair.0.name, pair.1.name)
                    let isSwapped = swappedKeys.contains(key)

                    // Determine left/right display according to swap state
                    let left = isSwapped ? pair.1 : pair.0   // Blue
                    let right = isSwapped ? pair.0 : pair.1  // Red

                    ZStack {
                        // Centered pair content
                        HStack(spacing: 12) {
                            coloredName(left, colorHint: .blue)

                            VStack(spacing: 2) {
                                Text("vs")
                                    .foregroundStyle(.secondary)
                                Button("↔️") {
                                    toggleSwap(for: key)
                                }
                                .buttonStyle(HoverTintButtonStyle(baseColor: Color(red: 0.20, green: 0.20, blue: 0.20),
                                                                  hoverColor: .gray))
                                .font(.subheadline)
                                .padding(.top, 2)
                            }
                            .frame(minWidth: 60)

                            coloredName(right, colorHint: .red)
                        }
                        .frame(maxWidth: .infinity, alignment: .center)

                        // Right-aligned Start button overlaid independently
                        HStack {
                            Spacer()
                            Button("⚔️ Start Match ⚔️") {
                                // Respect displayed order: left is Blue, right is Red
                                store.startMatch(blue: left.name, red: right.name)
                            }
                            .buttonStyle(HoverTintButtonStyle(baseColor: Color(red: 0.20, green: 0.20, blue: 0.20),
                                                              hoverColor: .gray))
                        }
                        .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                }
            }
        }
    }

    private func sideLabel(_ text: String) -> some View {
        Text(text)
            .font(.caption2)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 4)
    }

    private func coloredName(_ f: Fencer, colorHint: Color) -> some View {
        // Compare to tournament-wide max matches played
        let maxMP = store.fencers.map { $0.matchesPlayed }.max() ?? 0
        let diff = maxMP - f.matchesPlayed
        let baseColor: Color
        if diff >= 2 {
            baseColor = .teal
        } else if diff == 1 {
            baseColor = .green
        } else {
            baseColor = .primary
        }
        // Use the side color as the main cue; fairness color logic placeholder kept for future.
        return Text(f.name)
            .fontDesign(.monospaced)
            .foregroundStyle(colorHint)
            .overlay(
                Text(f.name).fontDesign(.monospaced).foregroundStyle(baseColor).opacity(0.0)
            )
    }

    private func suggestionKey(_ a: String, _ b: String) -> String {
        a < b ? "\(a)|\(b)" : "\(b)|\(a)"
    }

    private func toggleSwap(for key: String) {
        if swappedKeys.contains(key) {
            swappedKeys.remove(key)
        } else {
            swappedKeys.insert(key)
        }
    }
}
