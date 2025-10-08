import SwiftUI
import UniformTypeIdentifiers

struct MainTournamentView: View {
    @EnvironmentObject var store: TournamentStore
    @State private var exportPresented = false
    @State private var confirmDeletePresented = false

    private var tournamentTitle: String {
        guard let path = store.dbPath else { return "Tournament" }
        let url = URL(fileURLWithPath: path)
        return FileService.shared.parseTournamentName(from: url) ?? "Tournament"
    }

    // Binding to present an alert when store.alertMessage is non-nil
    private var isAlertPresented: Binding<Bool> {
        Binding(
            get: { store.alertMessage != nil },
            set: { presented in
                if !presented { store.alertMessage = nil }
            }
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(tournamentTitle).font(.title).bold()
                }

                Spacer()

                // Export CSV of leaderboard
                Button("📝 Export Results 📝") {
                    exportPresented = true
                }
                .buttonStyle(HoverTintButtonStyle(baseColor: Color(red: 0.10, green: 0.10, blue: 0.30),
                                                  hoverColor: .blue))
                .fileExporter(
                    isPresented: $exportPresented,
                    document: DataDocument(data: store.exportCSV()),
                    contentType: .commaSeparatedText,
                    defaultFilename: "leaderboard.csv"
                ) { _ in }

                // Export the DB file itself
                #if os(macOS)
                Button("📤 Export Tournament 📤") {
                    Task { await store.exportCurrentDB() }
                }
                .buttonStyle(HoverTintButtonStyle(baseColor: Color(red: 0.10, green: 0.10, blue: 0.30),
                                                  hoverColor: .blue))
                #endif

                // Delete the current tournament DB
                Button(role: .destructive) {
                    confirmDeletePresented = true
                } label: {
                    Text("🪦 Delete Tournament… 🪦")
                }
                .buttonStyle(HoverTintButtonStyle(baseColor: Color(red: 0.30, green: 0.10, blue: 0.10),
                                                  hoverColor: .red))
                .confirmationDialog(
                    "Delete current tournament?",
                    isPresented: $confirmDeletePresented,
                    titleVisibility: .visible
                ) {
                    Button("Delete", role: .destructive) {
                        Task { await store.deleteCurrentTournament() }
                    }
                    Button("Cancel", role: .cancel) { }
                } message: {
                    Text("This will permanently delete the database file and return to the startup screen.")
                }
            }
            .padding()

            Divider()

            HStack(alignment: .top, spacing: 16) {
                LeaderboardView()
                    .frame(minWidth: 300)
                VStack(spacing: 16) {
                    SuggestionsView()
                    OngoingMatchesView()
                    Spacer(minLength: 0) // Push notifications to the bottom
                    NotificationsView()
                }
                .frame(minWidth: 500, maxWidth: .infinity)
            }
            .padding()
        }
        .alert("Notice", isPresented: isAlertPresented, actions: {
            Button("OK", role: .cancel) { }
        }, message: {
            Text(store.alertMessage ?? "")
        })
    }
}

struct DataDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.commaSeparatedText] }
    var data: Data

    init(data: Data) { self.data = data }

    init(configuration: ReadConfiguration) throws {
        self.data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
