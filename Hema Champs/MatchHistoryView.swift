import SwiftUI
import UniformTypeIdentifiers

struct MatchHistoryView: View {
    @EnvironmentObject var store: TournamentStore
    @State private var exportPresented = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Spacer()
                Button("Export CSV") {
                    exportPresented = true
                }
                .buttonStyle(HoverTintButtonStyle(baseColor: Color(red: 0.10, green: 0.10, blue: 0.30),
                                                  hoverColor: .blue))
                .fileExporter(
                    isPresented: $exportPresented,
                    document: DataDocument(data: CSVExporter.matchesCSV(store.matches)),
                    contentType: .commaSeparatedText,
                    defaultFilename: "matches.csv"
                ) { _ in }
            }

            if store.matches.isEmpty {
                Text("No matches recorded yet.").foregroundStyle(.secondary)
            } else {
                Table(store.matches) {
                    TableColumn("Fencer A") { m in Text(m.fencerA) }
                    TableColumn("Score A") { m in Text("\(m.scoreA)") }.width(60)
                    TableColumn("Pen A") { m in Text("\(m.penaltiesA)") }.width(60)
                    TableColumn("Fencer B") { m in Text(m.fencerB) }
                    TableColumn("Score B") { m in Text("\(m.scoreB)") }.width(60)
                    TableColumn("Pen B") { m in Text("\(m.penaltiesB)") }.width(60)
                }
                .frame(minHeight: 260)
            }
        }
        .padding(.horizontal)
    }
}
