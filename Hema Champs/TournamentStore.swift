import Foundation
import SwiftUI
import Combine

@MainActor
final class TournamentStore: ObservableObject {

    // DB lifecycle
    @Published var dbPath: String?
    private var db: TournamentDB?

    // Data
    @Published var fencers: [Fencer] = []
    @Published var matches: [MatchRecord] = []
    @Published var leaderboard: [LeaderboardRow] = []

    // Registration gate
    @Published var registrationClosed: Bool = false

    // Ongoing (in-memory only)
    @Published var ongoing: [OngoingMatch] = []

    // UI state
    @Published var presentCreateNewTournament: Bool = false
    @Published var alertMessage: String?

    // Track tier inputs during registration
    private enum Tier { case advanced, novice }
    private enum EloInput {
        case known(Double)
        case tier(Tier)
    }
    private var pendingTier: [String: Tier] = [:]

    // Computed helpers
    var busyNames: Set<String> {
        Set(ongoing.flatMap { [$0.a, $0.b] })
    }

    var playedPairs: Set<Pair> {
        Set(matches.map { Pair($0.fencerA, $0.fencerB) })
    }

    var suggestedPairs: [(Fencer, Fencer)] {
        Matchmaker.suggestPairs(fencers: fencers, playedPairs: playedPairs, busy: busyNames)
    }

    // MARK: - Lifecycle

    func loadDatabase(at path: String) async {
        do {
            let url = URL(fileURLWithPath: path)
            guard FileService.shared.isValidDBFilename(url) else {
                alertMessage = "Invalid tournament filename. Expected: YYYY-MM-DD_Name.db"
                return
            }

            db = try TournamentDB(path: path)
            dbPath = path

            // If there are already matches, registration is considered finalized.
            let existingMatches = try db?.getAllMatches() ?? []
            registrationClosed = !existingMatches.isEmpty

            // Repair any past stats inconsistencies (safe/idempotent)
            try db?.recalcAllFencerStats()

            pendingTier.removeAll()
            ongoing.removeAll()
            await refresh()
        } catch {
            alertMessage = "Failed to open database: \(error.localizedDescription)"
        }
    }

    func createNewDatabase(named tournamentName: String) async {
        do {
            let path = try FileService.shared.createNewDBPath(tournamentName: tournamentName)
            try FileService.shared.ensureFileExists(at: path)
            await loadDatabase(at: path)
        } catch {
            alertMessage = "Failed to create database: \(error.localizedDescription)"
        }
    }

    func refresh() async {
        guard let db else { return }
        do {
            fencers = try db.getFencers()
            matches = try db.getAllMatches()
            leaderboard = try db.leaderboard()
        } catch {
            alertMessage = "Refresh failed: \(error.localizedDescription)"
        }
    }

    // MARK: - Registration

    private func parseEloOrTier(_ input: String) -> EloInput? {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if let doubleVal = Double(trimmed), doubleVal >= 1 {
            return .known(doubleVal)
        }
        switch trimmed.lowercased() {
            case "advanced": return .tier(.advanced)
            case "novice": return .tier(.novice)
            default: return nil
        }
    }

    func addFencer(name: String, elo: String) async {
        guard let db else { return }
        guard !registrationClosed else {
            alertMessage = "Registration is closed."
            return
        }
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else {
            alertMessage = "Name cannot be empty."
            return
        }
        guard let parsed = parseEloOrTier(elo) else {
            alertMessage = "Enter a positive Elo integer or 'advanced'/'novice'."
            return
        }
        do {
            switch parsed {
                case .known(let val):
                    try db.addFencer(name: trimmedName, elo: val)
                case .tier(let tier):
                    try db.addFencer(name: trimmedName, elo: 1.0)
                    pendingTier[trimmedName] = tier
            }
            await refresh()
        } catch {
            alertMessage = "Add fencer failed: \(error.localizedDescription)"
        }
    }

    func finalizeRegistration() {
        guard let db else { return }
        do {
            // Known Elo values (exclude those still pending a tier)
            let known = fencers
                .filter { pendingTier[$0.name] == nil }
                .map { max(1.0, $0.elo) }
                .sorted()

            let (advancedElo, noviceElo) = RegistrationEloAssigner.assignTierElos(from: known)

            for (name, tier) in pendingTier {
                let val = (tier == .advanced) ? advancedElo : noviceElo
                try db.setElo(name: name, elo: val)
            }

            pendingTier.removeAll()
            registrationClosed = true
            Task { await refresh() }
        } catch {
            alertMessage = "Finalize failed: \(error.localizedDescription)"
        }
    }

    func registrationRatingLabel(for fencer: Fencer) -> String {
        if let tier = pendingTier[fencer.name] {
            return tier == .advanced ? "Advanced" : "Novice"
        } else {
            return "Elo: \(eloFormatter.string(from: NSNumber(value: fencer.elo)) ?? "-")"
        }
    }

    // MARK: - Matches

    func startMatch(a: String, b: String) {
        guard registrationClosed else {
            alertMessage = "Finalize registration before starting matches."
            return
        }
        guard a != b else { return }
        guard !busyNames.contains(a), !busyNames.contains(b) else { return }
        ongoing.append(OngoingMatch(a: a, b: b))
    }

    func concludeMatch(_ item: OngoingMatch) async {
        guard let db else { return }
        guard let scoreA = Int(item.scoreA), let scoreB = Int(item.scoreB) else {
            alertMessage = "Scores must be integers (signed)."
            return
        }
        guard let penA = Int(item.penaltiesA), penA >= 0,
              let penB = Int(item.penaltiesB), penB >= 0 else {
            alertMessage = "Penalties must be unsigned integers."
            return
        }
        do {
            try db.recordMatch(a: item.a, b: item.b, scoreA: scoreA, scoreB: scoreB, penaltiesA: penA, penaltiesB: penB)
            ongoing.removeAll { $0.id == item.id }
            await refresh()
        } catch {
            alertMessage = "Failed to record match: \(error.localizedDescription)"
        }
    }

    func cancelOngoing(_ id: OngoingMatch.ID) {
        ongoing.removeAll { $0.id == id }
    }

    // MARK: - Export

    func exportCSV() -> Data {
        CSVExporter.leaderboardCSV(leaderboard)
    }

    // MARK: - Startup

    var availableDBs: [URL] {
        (try? FileService.shared.listDBFiles()) ?? []
    }

    // MARK: - Reset to Startup (Command+N)

    func resetToStartup() {
        // Drop the current session and return to StartupView
        dbPath = nil
        db = nil

        fencers.removeAll()
        matches.removeAll()
        leaderboard.removeAll()

        registrationClosed = false
        ongoing.removeAll()

        pendingTier.removeAll()
        alertMessage = nil
    }
}
