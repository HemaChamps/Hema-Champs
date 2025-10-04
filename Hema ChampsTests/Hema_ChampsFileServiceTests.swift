import Testing
import Foundation
@testable import Hema_Champs

@Suite("FileService filename parsing")
struct FileServiceParsingTests {

    @Test
    func acceptsValid() throws {
        let url = URL(fileURLWithPath: "/Users/me/Documents/2025-10-04_MyEvent.db")
        #expect(FileService.shared.isValidDBFilename(url))
        #expect(FileService.shared.parseTournamentName(from: url) == "MyEvent")
    }

    @Test
    func rejectsInvalid() throws {
        let urls = [
            URL(fileURLWithPath: "/x/2025-13-99_Name.db"), // bad date
            URL(fileURLWithPath: "/x/2025-10-04_.db"),     // empty name
            URL(fileURLWithPath: "/x/NoDate_Name.db"),     // no date
            URL(fileURLWithPath: "/x/2025-10-04-Name.db"), // hyphen instead of underscore
            URL(fileURLWithPath: "/x/2025-10-04_Name.sqlite") // wrong ext
        ]
        for u in urls {
            #expect(!FileService.shared.isValidDBFilename(u))
            #expect(FileService.shared.parseTournamentName(from: u) == nil)
        }
    }
}
