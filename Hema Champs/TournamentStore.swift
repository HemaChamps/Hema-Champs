import Foundation
import SwiftUI
import Combine

@MainActor
final class TournamentStore: ObservableObject {

    // Simple tab routing for the main TabView
    enum Tab: Hashable {
        case board, history, stats
    }

    @Published var selectedTab: Tab = .board
    @Published var selectedFencerName: String?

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
        Set(ongoing.flatMap { [$0.blueName, $0.redName] })
    }

    var playedPairs: Set<Pair> {
        Set(matches.map { Pair($0.blue.fencer, $0.red.fencer) })
    }

    var suggestedPairs: [(Fencer, Fencer)] {
        Matchmaker.suggestPairs(fencers: fencers.filter { !$0.terminated }, playedPairs: playedPairs, busy: busyNames)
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
            selectedTab = .board
            selectedFencerName = nil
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

            // Ensure a valid selected fencer whenever fencers are available.
            if fencers.isEmpty {
                if selectedFencerName != nil {
                    selectedFencerName = nil
                }
            } else {
                if let sel = selectedFencerName, fencers.contains(where: { $0.name == sel }) {
                    // keep current
                } else {
                    selectedFencerName = fencers.first?.name
                }
            }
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
    
    func terminateFencer(_ name: String) async {
        guard let db else { return }
        do {
            try db.terminateFencer(name: name)
            await refresh()
        } catch {
            alertMessage = "Failed to terminate fencer: \(error.localizedDescription)"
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

            // Snapshot current Elo as the baseline for Elo recomputation on rollbacks
            try db.setInitialEloFromCurrent()
            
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

    func startMatch(blue: String, red: String) {
        guard registrationClosed else {
            alertMessage = "Finalize registration before starting matches."
            return
        }
        guard blue != red else { return }
        guard !busyNames.contains(blue), !busyNames.contains(red) else { return }
        ongoing.append(OngoingMatch(id: UUID(), blueName: blue, redName: red, blueScore: "0", redScore: "0", bluePenalties: "0", redPenalties: "0"))
    }

    enum DQSide { case blue, red }

    /// Conclude a match, with optional DQ.
    func concludeMatch(_ item: OngoingMatch, dqSide: DQSide? = nil) async {
        guard let db else { return }
        guard let blueScore = Int(item.blueScore), let redScore = Int(item.redScore) else {
            alertMessage = "Scores must be integers (signed)."
            return
        }
        guard let bluePen = Int(item.bluePenalties), bluePen >= 0,
              let redPen = Int(item.redPenalties), redPen >= 0 else {
            alertMessage = "Penalties must be unsigned integers."
            return
        }
        do {
            let dbDQSide: TournamentDB.DQSide? = dqSide.map { $0 == .blue ? .blue : .red }
            try db.recordMatch(
                blue: item.blueName,
                red: item.redName,
                blueScore: blueScore,
                redScore: redScore,
                bluePenalties: bluePen,
                redPenalties: redPen,
                dqSide: dbDQSide
            )
            ongoing.removeAll { $0.id == item.id }
            await refresh()
        } catch {
            alertMessage = "Failed to record match: \(error.localizedDescription)"
        }
    }

    func cancelOngoing(_ id: OngoingMatch.ID) {
        ongoing.removeAll { $0.id == id }
    }

    func rollback(match: MatchRecord) async {
        guard let db else { return }
        let blue = match.blue.fencer
        let red = match.red.fencer

        // Ensure both are free
        guard !busyNames.contains(blue), !busyNames.contains(red) else {
            alertMessage = "Cannot rollback: one of the fencers is already in an ongoing match."
            return
        }

        do {
            try db.deleteMatch(blue: blue, red: red)
            await refresh()
            startMatch(blue: blue, red: red)
        } catch {
            alertMessage = "Failed to rollback match: \(error.localizedDescription)"
        }
    }

    // MARK: - Export

    func exportCSV() -> Data {
        CSVExporter.leaderboardCSV(leaderboard)
    }

    #if os(macOS)
    func exportCurrentDB() async {
        guard let path = dbPath else {
            alertMessage = "No tournament loaded."
            return
        }
        let sourceURL = URL(fileURLWithPath: path)
        let defaultName = sourceURL.lastPathComponent
        if let destURL = await FileService.shared.chooseExportDBURL(defaultFilename: defaultName) {
            do {
                try FileService.shared.exportDB(from: sourceURL, to: destURL)
                alertMessage = "Exported database to \(destURL.path)"
            } catch {
                alertMessage = "Export failed: \(error.localizedDescription)"
            }
        }
    }
    #endif

    // MARK: - Startup

    var availableDBs: [URL] {
        (try? FileService.shared.listDBFiles()) ?? []
    }

    func notifyFileListChanged() {
        // Defer the manual publish to avoid re-entrant publishes during view updates.
        Task { @MainActor in
            self.objectWillChange.send()
        }
    }

    // MARK: - Delete / Reset

    func deleteCurrentTournament() async {
        guard let path = dbPath else {
            alertMessage = "No tournament loaded."
            return
        }
        do {
            try FileService.shared.deleteDB(at: URL(fileURLWithPath: path))
            resetToStartup()
            alertMessage = "Tournament deleted."
        } catch {
            alertMessage = "Delete failed: \(error.localizedDescription)"
        }
    }

    func deleteTournament(at url: URL) async {
        // If deleting the currently opened DB, also reset to startup.
        do {
            try FileService.shared.deleteDB(at: url)
            if let current = dbPath, URL(fileURLWithPath: current).standardizedFileURL == url.standardizedFileURL {
                resetToStartup()
            } else {
                notifyFileListChanged()
            }
        } catch {
            alertMessage = "Delete failed: \(error.localizedDescription)"
        }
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
        selectedTab = .board
        selectedFencerName = nil
        alertMessage = nil
    }
}
