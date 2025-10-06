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
                        Text("\(m.a) vs \(m.b)")
                        Spacer()
                        TextField("Score A", text: binding(for: m, keyPath: \.scoreA))
                            .frame(width: 60)
                            .textFieldStyle(.roundedBorder)
                        TextField("Score B", text: binding(for: m, keyPath: \.scoreB))
                            .frame(width: 60)
                            .textFieldStyle(.roundedBorder)
                        Text("Pen A:")
                        TextField("0", text: binding(for: m, keyPath: \.penaltiesA))
                            .frame(width: 50)
                            .textFieldStyle(.roundedBorder)
                        Text("Pen B:")
                        TextField("0", text: binding(for: m, keyPath: \.penaltiesB))
                            .frame(width: 50)
                            .textFieldStyle(.roundedBorder)
                        Button("Conclude") {
                            Task { await store.concludeMatch(m) }
                        }
                        .buttonStyle(HoverTintButtonStyle(baseColor: Color(red: 0.10, green: 0.10, blue: 0.30),
                                                          hoverColor: .blue))
                        Button("Cancel") {
                            store.cancelOngoing(m.id)
                        }
                        .buttonStyle(HoverTintButtonStyle(baseColor: Color(red: 0.30, green: 0.10, blue: 0.10),
                                                          hoverColor: .red))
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
