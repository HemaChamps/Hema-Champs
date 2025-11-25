import SwiftUI

struct SuggestionsView: View {
    @EnvironmentObject var store: TournamentStore

    @State private var nameWidth: CGFloat = 0
    @State private var swappedKeys: Set<String> = []

    var body: some View {
        VStack(alignment: .center, spacing: 8) {
            Text("Suggested Pairs").font(.headline)
            if store.suggestedPairs.isEmpty {
                Text("No pairs available").foregroundStyle(.secondary)
            } else {
                let pairs = Array(store.suggestedPairs.prefix(3))
                // Find widest name in visible suggestions
                let allNames = pairs.flatMap { [$0.0.name, $0.1.name] }
                let longest = allNames.max(by: { $1.count > $0.count }) ?? ""
                // Use a hidden Text view to let SwiftUI measure width for frame
                HStack { // helper to measure width
                    Text(longest)
                        .fontDesign(.monospaced)
                        .background(WidthGetter())
                        .opacity(0)
                }
                .frame(height: 0) // invisible

                ForEach(pairs.indices, id: \.self) { idx in
                    let pair = pairs[idx]
                    let key = suggestionKey(pair.0.name, pair.1.name)
                    let isSwapped = swappedKeys.contains(key)
                    let left = isSwapped ? pair.1 : pair.0
                    let right = isSwapped ? pair.0 : pair.1

                    ZStack {
                        HStack(spacing: 12) {
                            coloredName(left, colorHint: .blue)
                                .frame(width: nameWidth, alignment: .trailing)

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
                                .frame(width: nameWidth, alignment: .leading)
                        }
                        .frame(maxWidth: .infinity, alignment: .center)

                        HStack {
                            Spacer()
                            Button("⚔️ Start Match ⚔️") {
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
        // Listen for width changes from invisible Text
        .onPreferenceChange(NameWidthKey.self) { width in
            if width > 0, abs(width - nameWidth) > 1 {
                nameWidth = width
            }
        }
    }

    private func coloredName(_ f: Fencer, colorHint: Color) -> some View {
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

// MARK: - SwiftUI width reader

private struct WidthGetter: View {
    var body: some View {
        GeometryReader { proxy in
            Color.clear
                .preference(key: NameWidthKey.self, value: proxy.size.width)
        }
    }
}

private struct NameWidthKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}
