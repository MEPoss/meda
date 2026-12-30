import Foundation
import Testing
@testable import MedaCore

struct LibraryFileTests {
    @Test func filesOfOneElementShareTheName() {
        #expect(LibraryFile.name(.original, main: "IMG_1.HEIC", resource: "IMG_1.HEIC") == "IMG_1.HEIC")
        #expect(LibraryFile.name(.original, main: "IMG_1.HEIC", resource: "video.MOV") == "IMG_1.MOV")
        #expect(LibraryFile.name(.edited, main: "IMG_1.HEIC", resource: "FullSizeRender.jpeg") == "IMG_1_edited.jpeg")
    }

    @Test func dayFollowsTheClockOfTheMac() throws {
        let instant = try #require(ISO8601DateFormatter().date(from: "2026-05-16T22:30:00Z"))
        let rome = try #require(TimeZone(identifier: "Europe/Rome"))
        #expect(FolderPlan.folder(for: LibraryFile.wallClock(instant, zone: rome)) == "2026/2026-05-17")
    }
}
