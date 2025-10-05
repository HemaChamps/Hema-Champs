import SwiftUI
import UniformTypeIdentifiers
#if os(macOS)
import AppKit
#endif

struct MainTournamentView: View {
    @EnvironmentObject var store: TournamentStore
    @State private var exportPresented = false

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
                    if let path = store.dbPath {
                        HStack(spacing: 8) {
                            Text(path)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                            #if os(macOS)
                            Button("Reveal in Finder") {
                                NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
                            }
                            .buttonStyle(.link)
                            #endif
                        }
                    }
                }

                Spacer()

                Button("Export CSV") {
                    exportPresented = true
                }
                .fileExporter(
                    isPresented: $exportPresented,
                    document: DataDocument(data: store.exportCSV()),
                    contentType: .commaSeparatedText,
                    defaultFilename: "leaderboard.csv"
                ) { _ in }
            }
            .padding()

            Divider()

            HStack(alignment: .top, spacing: 16) {
                LeaderboardView()
                    .frame(minWidth: 360)
                VStack(spacing: 16) {
                    SuggestionsView()
                    OngoingMatchesView()
                    Spacer(minLength: 0) // Push notifications to the bottom
                    NotificationsView()
                }
                .frame(maxWidth: .infinity)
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

