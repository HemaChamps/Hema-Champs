import SwiftUI

struct OngoingMatchesView: View {
    @EnvironmentObject var store: TournamentStore

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Ongoing Matches").font(.headline)
            if store.ongoing.isEmpty {
                Text("No ongoing matches").foregroundStyle(.secondary)
            } else {
                ForEach(store.ongoing) { m in
                    HStack(spacing: 8) {
                        VStack(spacing: 8) {
                            HStack(spacing: 8) {
                                Text("Score 🏆")
                                TextField("0", text: binding(for: m, keyPath: \.scoreA))
                                    .frame(width: 30)
                                    .textFieldStyle(.roundedBorder)
                            }
                            HStack(spacing: 8) {
                                Text("Cards ⚠️")
                                TextField("0", text: binding(for: m, keyPath: \.penaltiesA))
                                    .frame(width: 30)
                                    .textFieldStyle(.roundedBorder)
                            }
                        }
                        Spacer()
                        Text("\(m.a)").foregroundStyle(.blue).fontWeight(.bold)
                        Text(" vs ").foregroundStyle(.secondary)
                        Text("\(m.b)").foregroundStyle(.red).fontWeight(.bold)
                        Spacer()
                        VStack(spacing: 8) {
                            HStack(spacing: 8) {
                                Text("Score 🏆")
                                TextField("0", text: binding(for: m, keyPath: \.scoreB))
                                    .frame(width: 30)
                                    .textFieldStyle(.roundedBorder)
                            }
                            HStack(spacing: 8) {
                                Text("Cards ⚠️")
                                TextField("0", text: binding(for: m, keyPath: \.penaltiesB))
                                    .frame(width: 30)
                                    .textFieldStyle(.roundedBorder)
                            }
                        }
                        Spacer()
                        VStack(spacing: 8) {
                            Button("🏆 Conclude 🏆") {
                                Task { await store.concludeMatch(m) }
                            }
                            .buttonStyle(HoverTintButtonStyle(baseColor: Color(red: 0.10, green: 0.10, blue: 0.30),
                                                              hoverColor: .blue))
                            Button("🗑️ Cancel 🗑️") {
                                store.cancelOngoing(m.id)
                            }
                            .buttonStyle(HoverTintButtonStyle(baseColor: Color(red: 0.30, green: 0.10, blue: 0.10),
                                                              hoverColor: .red))
                        }
                    }
                }
            }
        }
    }

    private func binding<T>(for m: OngoingMatch, keyPath: WritableKeyPath<OngoingMatch, T>) -> Binding<T> {
        Binding(
            get: {
                store.ongoing.first(where: { $0.id == m.id })?[keyPath: keyPath] ?? m[keyPath: keyPath]
            },
            set: { newValue in
                if let idx = store.ongoing.firstIndex(where: { $0.id == m.id }) {
                    store.ongoing[idx][keyPath: keyPath] = newValue
                }
            }
        )
    }
}
