import SwiftUI

struct NotificationsView: View {
    @EnvironmentObject var store: TournamentStore

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Notifications").font(.headline)
            ForEach(notifications(), id: \.message) { note in
                HStack(spacing: 6) {
                    Circle()
                        .fill(note.color)
                        .frame(width: 8, height: 8)
                    Text(note.message)
                        .foregroundStyle(note.color)
                }
            }
        }
    }

    private struct Note: Hashable {
        let message: String
        let color: Color
    }

    private func notifications() -> [Note] {
        var notes: [Note] = []

        // Fairness: look at available fencers only
        let available = store.fencers.filter { !store.busyNames.contains($0.name) }
        let maxMP = available.map { $0.matchesPlayed }.max() ?? 0
        let minMP = available.map { $0.matchesPlayed }.min() ?? 0
        let delta = maxMP - minMP

        if delta >= 2 {
            notes.append(Note(message: "Some available fencers are 2+ matches behind.", color: .red))
        } else if delta == 1 {
            notes.append(Note(message: "Some available fencers are 1 match behind.", color: .orange))
        }

        switch store.suggestedPairs.count {
        case 0:
            notes.append(Note(message: "No pairs available.", color: .red))
        case 1:
            notes.append(Note(message: "Only 1 pair available.", color: .orange))
        case 2:
            notes.append(Note(message: "Only 2 pairs available.", color: .orange))
        default:
            break
        }

        if notes.isEmpty {
            notes.append(Note(message: "No notifications", color: .secondary))
        }
        return notes
    }
}
