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
                Button("💥 Create 💥") {
                    Task { await store.createNewDatabase(named: newName) }
                }
                .buttonStyle(HoverTintButtonStyle(baseColor: Color(red: 0.10, green: 0.10, blue: 0.30),
                                                  hoverColor: .blue))
                .disabled(newName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                Button("📥 Import Tournament 📥") {
                    importPresented = true
                }
                .buttonStyle(HoverTintButtonStyle(baseColor: Color(red: 0.10, green: 0.10, blue: 0.30),
                                                  hoverColor: .blue))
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
                        Button("🗃️ Open 🗃️") {
                            Task { await store.loadDatabase(at: url.path) }
                        }
                        .buttonStyle(HoverTintButtonStyle(baseColor: Color(red: 0.20, green: 0.20, blue: 0.20),
                                                          hoverColor: .gray))
                    }
                )
            }
            .frame(minHeight: 200)

            if let msg = store.alertMessage {
                Text(msg).foregroundStyle(.red)
            }

            Spacer()
        }
        .padding()
    }
}
