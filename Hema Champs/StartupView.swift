import SwiftUI
import UniformTypeIdentifiers

struct StartupView: View {
    @EnvironmentObject var store: TournamentStore
    @State private var newName: String = ""
    @State private var importPresented = false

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
                        // Access security-scoped URL if needed
                        let needsAccess = url.startAccessingSecurityScopedResource()
                        defer { if needsAccess { url.stopAccessingSecurityScopedResource() } }
                        do {
                            let dest = try FileService.shared.importDB(from: url)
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
                HStack {
                    Text(url.lastPathComponent)
                    Spacer()
                    Button("Open") {
                        Task { await store.loadDatabase(at: url.path) }
                    }
                }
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
