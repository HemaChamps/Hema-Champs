import SwiftUI

struct RegistrationView: View {
    @EnvironmentObject var store: TournamentStore
    @State private var name: String = ""

    private enum RatingChoice: String, CaseIterable, Identifiable {
        case known, advanced, novice
        var id: Self { self }
        var label: String {
            switch self {
            case .known: return "Known Elo"
            case .advanced: return "Advanced"
            case .novice: return "Novice"
            }
        }
    }

    @State private var choice: RatingChoice = .known
    @State private var knownElo: Double? = nil

    private let integerFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.allowsFloats = false
        f.minimum = 1
        return f
    }()

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Registration").font(.largeTitle).bold()

            HStack {
                Spacer()
                Button("Finalize Registration") {
                    store.finalizeRegistration()
                }
                .buttonStyle(.borderedProminent)
                .disabled(store.fencers.count < 2)
            }

            List {
                ForEach(store.fencers) { f in
                    HStack {
                        Text(f.name)
                        Spacer()
                        Text(store.registrationRatingLabel(for: f))
                            .monospacedDigit()
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 12) {
                        TextField("Fencer name", text: $name)
                            .textFieldStyle(.roundedBorder)
                            .frame(maxWidth: 280)

                        Picker(selection: $choice) {
                            ForEach(RatingChoice.allCases) { c in
                                if c == .known {
                                    HStack(spacing: 6) {
                                        Text(c.label)
                                        TextField("Elo", value: $knownElo, formatter: integerFormatter)
                                            .textFieldStyle(.roundedBorder)
                                            .frame(width: 120)
                                            .disabled(choice != .known)
                                            .opacity(choice == .known ? 1.0 : 0.35)
                                    }
                                    .tag(c)
                                } else {
                                    Text(c.label).tag(c)
                                }
                            }
                        } label: {
                            EmptyView()
                        }
                        .labelsHidden()
                        .pickerStyle(.radioGroup)

                        Button("Add") {
                            let inputName = name
                            let eloString: String
                            switch choice {
                            case .known:
                                guard let val = knownElo, val > 0 else { return }
                                eloString = String(Int(val.rounded()))
                            case .advanced:
                                eloString = "advanced"
                            case .novice:
                                eloString = "novice"
                            }
                            Task {
                                await store.addFencer(name: inputName, elo: eloString)
                                await MainActor.run {
                                    name = ""
                                    knownElo = nil
                                    choice = .known
                                }
                            }
                        }
                        .disabled(!isAddEnabled)
                    }

                    Text("Choose Advanced/Novice or enter a known Elo (positive integer). Advanced/Novice will be assigned at finalization.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(minHeight: 200, maxHeight: .infinity)

            if let msg = store.alertMessage {
                Text(msg).foregroundStyle(.red)
            }
        }
        .padding()
    }

    private var isAddEnabled: Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        switch choice {
        case .known:
            if let val = knownElo { return val > 0 }
            return false
        case .advanced, .novice:
            return true
        }
    }
}
