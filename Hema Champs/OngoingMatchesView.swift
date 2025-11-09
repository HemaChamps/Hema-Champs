import SwiftUI

struct OngoingMatchesView: View {
    @EnvironmentObject var store: TournamentStore

    @State private var confirmDQPresented: Bool = false
    @State private var pendingDQ: (match: OngoingMatch, side: TournamentStore.DQSide)? = nil
    @State private var confirmText: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Ongoing Matches").font(.headline)
            if store.ongoing.isEmpty {
                Text("No ongoing matches").foregroundStyle(.secondary)
            } else {
                // Leading divider before each row
                ForEach(store.ongoing) { m in
                    VStack(spacing: 12) {
                        Divider()
                            .padding(.horizontal, 4)

                        HStack(spacing: 8) {
                            VStack(spacing: 8) {
                                HStack(spacing: 8) {
                                    Text("Score 🏆")
                                    TextField("0", text: binding(for: m, keyPath: \.blueScore))
                                        .frame(width: 30)
                                        .textFieldStyle(.roundedBorder)
                                }
                                HStack(spacing: 8) {
                                    Text("Cards ⚠️")
                                    TextField("0", text: binding(for: m, keyPath: \.bluePenalties))
                                        .frame(width: 30)
                                        .textFieldStyle(.roundedBorder)
                                }
                                Button("🚫 DQ 🔵") {
                                    presentDQConfirm(for: m, side: .blue)
                                }
                                .buttonStyle(HoverTintButtonStyle(baseColor: Color(red: 0.10, green: 0.10, blue: 0.10),
                                                                  hoverColor: .gray))
                            }
                            Spacer()
                            Text(m.blueName)
                                .fontDesign(.monospaced)
                                .foregroundStyle(.blue)
                                .fontWeight(.bold)
                            Text(" vs ").foregroundStyle(.secondary)
                            Text(m.redName)
                                .fontDesign(.monospaced)
                                .foregroundStyle(.red)
                                .fontWeight(.bold)
                            Spacer()
                            VStack(spacing: 8) {
                                HStack(spacing: 8) {
                                    Text("Score 🏆")
                                    TextField("0", text: binding(for: m, keyPath: \.redScore))
                                        .frame(width: 30)
                                        .textFieldStyle(.roundedBorder)
                                }
                                HStack(spacing: 8) {
                                    Text("Cards ⚠️")
                                    TextField("0", text: binding(for: m, keyPath: \.redPenalties))
                                        .frame(width: 30)
                                        .textFieldStyle(.roundedBorder)
                                }
                                Button("🚫 DQ 🔴") {
                                    presentDQConfirm(for: m, side: .red)
                                }
                                .buttonStyle(HoverTintButtonStyle(baseColor: Color(red: 0.10, green: 0.10, blue: 0.10),
                                                                  hoverColor: .gray))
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
        .confirmationDialog(
            "Confirm Disqualification",
            isPresented: $confirmDQPresented,
            titleVisibility: .visible
        ) {
            Button("Confirm DQ", role: .destructive) {
                if let pending = pendingDQ {
                    Task { await store.concludeMatchWithDQ(pending.match, dqSide: pending.side) }
                }
                pendingDQ = nil
            }
            Button("Cancel", role: .cancel) {
                pendingDQ = nil
            }
        } message: {
            Text(confirmText)
        }
    }

    private func presentDQConfirm(for m: OngoingMatch, side: TournamentStore.DQSide) {
        // Lookup prior DQ count
        let fencerName = (side == .blue) ? m.blueName : m.redName
        let prevDQ = store.fencers.first(where: { $0.name == fencerName })?.disqualificationCount ?? 0
        confirmText = "\(fencerName) currently has \(prevDQ) prior disqualification\(prevDQ == 1 ? "" : "s"). Conclude this match with a DQ? This sets \(fencerName)'s score to 0 and forces a loss; the opponent keeps their scored points; penalties remain as entered."
        pendingDQ = (m, side)
        confirmDQPresented = true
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
