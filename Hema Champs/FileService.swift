import Foundation
#if os(macOS)
import AppKit
import UniformTypeIdentifiers
#endif

final class FileService {
    static let shared = FileService()
    private init() {}

    enum FileServiceError: Error {
        case documentsUnavailable
        case sourceNotFound
        case invalidDestination
    }

    func documentsDirectory() throws -> URL {
        let urls = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)
        guard let url = urls.first else { throw FileServiceError.documentsUnavailable }
        return url
    }

    func listDBFiles() throws -> [URL] {
        let dir = try documentsDirectory()
        let contents = try FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)
        return contents.filter { $0.pathExtension.lowercased() == "db" }.sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    func sanitizedName(_ name: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "_- "))
        return name.unicodeScalars.map { allowed.contains($0) ? Character($0) : "-" }.reduce("", { $0 + String($1) }).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // Suggest a default filename like YYYY-MM-DD_TournamentName.db
    func suggestedDBFilename(tournamentName: String) -> String {
        let date = ISO8601DateFormatter()
        date.formatOptions = [.withFullDate]
        let today = date.string(from: Date())
        let safeName = sanitizedName(tournamentName).replacingOccurrences(of: " ", with: "")
        return "\(today)_\(safeName).db"
    }

    func createNewDBPath(tournamentName: String) throws -> String {
        let file = suggestedDBFilename(tournamentName: tournamentName)
        let url = try documentsDirectory().appendingPathComponent(file)
        return url.path
    }

    func ensureFileExists(at path: String) throws {
        if !FileManager.default.fileExists(atPath: path) {
            FileManager.default.createFile(atPath: path, contents: nil)
        }
    }

    // MARK: - Filename parsing/validation

    // Returns the tournament name if filename matches "YYYY-MM-DD_Name.db"
    func parseTournamentName(from url: URL) -> String? {
        guard url.pathExtension.lowercased() == "db" else { return nil }
        let base = url.deletingPathExtension().lastPathComponent
        let parts = base.split(separator: "_", maxSplits: 1, omittingEmptySubsequences: false)
        guard parts.count == 2 else { return nil }
        let datePart = String(parts[0])
        let namePart = String(parts[1])
        guard !namePart.isEmpty else { return nil }
        let fmt = ISO8601DateFormatter()
        fmt.formatOptions = [.withFullDate]
        guard fmt.date(from: datePart) != nil else { return nil }
        return namePart
    }

    func isValidDBFilename(_ url: URL) -> Bool {
        parseTournamentName(from: url) != nil
    }

    // MARK: - Import

    // Import a DB file into the app’s Documents, resolving name collisions.
    func importDB(from sourceURL: URL) throws -> URL {
        let dir = try documentsDirectory()
        let ext = sourceURL.pathExtension
        let base = sourceURL.deletingPathExtension().lastPathComponent

        var candidate = dir.appendingPathComponent(sourceURL.lastPathComponent)
        var idx = 2
        while FileManager.default.fileExists(atPath: candidate.path) {
            let newName = ext.isEmpty ? "\(base) (\(idx))" : "\(base) (\(idx)).\(ext)"
            candidate = dir.appendingPathComponent(newName)
            idx += 1
        }

        try FileManager.default.copyItem(at: sourceURL, to: candidate)
        return candidate
    }

    // MARK: - Delete

    func deleteDB(at url: URL) throws {
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        try FileManager.default.removeItem(at: url)
    }

    // MARK: - Export (copy DB to user-chosen destination)

    func exportDB(from sourceURL: URL, to destinationURL: URL) throws {
        guard FileManager.default.fileExists(atPath: sourceURL.path) else { throw FileServiceError.sourceNotFound }
        let destDir = destinationURL.deletingLastPathComponent()
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: destDir.path, isDirectory: &isDir), isDir.boolValue else {
            throw FileServiceError.invalidDestination
        }
        // If a file exists at destination, replace it.
        if FileManager.default.fileExists(atPath: destinationURL.path) {
            try FileManager.default.removeItem(at: destinationURL)
        }
        try FileManager.default.copyItem(at: sourceURL, to: destinationURL)
    }

    #if os(macOS)
    // Optional helpers if you later want Save/Open panels
    func chooseSaveURL(defaultFilename: String) async -> URL? {
        await MainActor.run {
            let panel = NSSavePanel()
            panel.title = "Create Tournament Database"
            panel.nameFieldStringValue = defaultFilename
            panel.canCreateDirectories = true
            if #available(macOS 12.0, *) {
                let dbType = UTType(filenameExtension: "db") ?? .data
                panel.allowedContentTypes = [dbType]
            } else {
                panel.allowedFileTypes = ["db"]
            }
            return panel.runModal() == .OK ? panel.url : nil
        }
    }

    func chooseOpenURL() async -> URL? {
        await MainActor.run {
            let panel = NSOpenPanel()
            panel.title = "Open Tournament Database"
            panel.canChooseDirectories = false
            panel.canChooseFiles = true
            panel.allowsMultipleSelection = false
            if #available(macOS 12.0, *) {
                let dbType = UTType(filenameExtension: "db") ?? .data
                panel.allowedContentTypes = [dbType]
            } else {
                panel.allowedFileTypes = ["db"]
            }
            return panel.runModal() == .OK ? panel.url : nil
        }
    }

    func chooseExportDBURL(defaultFilename: String) async -> URL? {
        await MainActor.run {
            let panel = NSSavePanel()
            panel.title = "Export Tournament Database"
            panel.nameFieldStringValue = defaultFilename
            panel.canCreateDirectories = true
            if #available(macOS 12.0, *) {
                let dbType = UTType(filenameExtension: "db") ?? .data
                panel.allowedContentTypes = [dbType]
            } else {
                panel.allowedFileTypes = ["db"]
            }
            return panel.runModal() == .OK ? panel.url : nil
        }
    }
    #endif
}

