import SwiftUI
import UniformTypeIdentifiers

struct StartupView: View {
    @EnvironmentObject var store: TournamentStore
    @State private var newName: String = ""
    @State private var importPresented = false
    @State private var confirmDeleteURL: URL?

    private let dbUTType = UTType(filenameExtension: "db") ?? .data

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Hema Champs").font(.largeTitle).bold()

            HStack(spacing: 8) {
                TextField("New tournament name…", text: $newName)
                    .textFieldStyle(.roundedBorder)
                    .frame(maxWidth: 400)
                Button("Create") {
                    Task { await store.createNewDatabase(named: newName) }
                }
                .disabled(newName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                Button("Import…") {
                    importPresented = true
                }
                .fileImporter(isPresented: $importPresented,
                              allowedContentTypes: [dbUTType],
                              allowsMultipleSelection: false) { result in
                    switch result {
                    case .success(let urls):
                        guard let url = urls.first else { return }
                        let needsAccess = url.startAccessingSecurityScopedResource()
                        defer { if needsAccess { url.stopAccessingSecurityScopedResource() } }
                        do {
                            let dest = try FileService.shared.importDB(from: url)
                            store.notifyFileListChanged()
                            Task { await store.loadDatabase(at: dest.path) }
                        } catch {
                            store.alertMessage = "Import failed: \(error.localizedDescription)"
                        }
                    case .failure(let error):
                        store.alertMessage = "Import canceled: \(error.localizedDescription)"
                    }
                }
            }

            Divider()

            Text("Existing tournaments in Documents")
                .font(.headline)

            List(store.availableDBs, id: \.self) { url in
                HoverFlashRow(
                    onDoubleClick: { Task { await store.loadDatabase(at: url.path) } },
                    content: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(url.lastPathComponent)
                            if let name = FileService.shared.parseTournamentName(from: url) {
                                Text(name).font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                    },
                    trailing: {
                        Button("Open") {
                            Task { await store.loadDatabase(at: url.path) }
                        }
                        .buttonStyle(HoverTintButtonStyle(baseColor: Color(red: 0.10, green: 0.10, blue: 0.40),
                                                          hoverColor: .blue))

                        Button("Delete") {
                            confirmDeleteURL = url
                        }
                        .buttonStyle(HoverTintButtonStyle(baseColor: Color(red: 0.40, green: 0.10, blue: 0.10),
                                                          hoverColor: .red))
                    }
                )
            }
            .frame(minHeight: 200)
            .confirmationDialog(
                "Delete selected tournament?",
                isPresented: Binding(
                    get: { confirmDeleteURL != nil },
                    set: { if !$0 { confirmDeleteURL = nil } }
                ),
                titleVisibility: .visible
            ) {
                Button("Delete", role: .destructive) {
                    if let url = confirmDeleteURL {
                        Task {
                            await store.deleteTournament(at: url)
                            confirmDeleteURL = nil
                        }
                    }
                }
                Button("Cancel", role: .cancel) {
                    confirmDeleteURL = nil
                }
            } message: {
                if let url = confirmDeleteURL {
                    Text("This will permanently delete \(url.lastPathComponent).")
                } else {
                    Text("This will permanently delete the selected tournament.")
                }
            }

            if let msg = store.alertMessage {
                Text(msg).foregroundStyle(.red)
            }

            Spacer()
        }
        .padding()
    }
}
