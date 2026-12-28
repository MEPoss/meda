import Foundation
import Testing
@testable import MedaCore

struct FolderPlanTests {
    let root = FileManager.default.temporaryDirectory.appending(path: "meda-\(UUID().uuidString)").standardizedFileURL
    var output: URL { root.appending(path: "ordinate") }

    @discardableResult private func file(_ path: String, _ text: String) throws -> URL {
        let url = root.appending(path: path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)
        return url
    }
    private func date(_ text: String) -> Date? { MetadataDate.parse(text)?.date }
    private func text(_ path: String) -> String? { try? String(contentsOf: output.appending(path: path), encoding: .utf8) }
    private func found() -> [String] {
        (FileManager.default.enumerator(atPath: output.path)?.allObjects as? [String] ?? []).filter { !$0.contains(".DS_Store") && $0.contains(".") }.sorted()
    }

    @Test func dayDoesNotSlip() {
        #expect(FolderPlan.folder(for: date("2025:12:31 23:59:59")!) == "2025/2025-12-31")
        #expect(FolderPlan.folder(for: date("2026:01:01 00:00:00")!) == "2026/2026-01-01")
    }

    @Test func copiesAndLeavesOriginals() async throws {
        let day = date("2026:05:16 06:12:00")
        let a = try file("a/alba.jpg", "uno"), b = try file("b/alba.jpg", "due"), lost = try file("a/ignota.jpg", "x")
        try file("ordinate/2026/2026-05-16/ALBA.jpg", "altro")
        let plan = try await FolderPlan.make([(a, day), (b, day), (lost, nil)], in: output)
        #expect(plan.undated == [lost])
        #expect(plan.renamed == 2)
        #expect(plan.folders == [.init(id: "2026/2026-05-16", count: 2)])
        #expect(found().count == 1)
        let result = await plan.run { _ in }
        #expect(result.copied == 2 && result.failures.isEmpty)
        #expect(text("2026/2026-05-16/ALBA.jpg") == "altro")
        #expect(text("2026/2026-05-16/alba 2.jpg") == "uno")
        #expect(text("2026/2026-05-16/alba 3.jpg") == "due")
        #expect(try String(contentsOf: a, encoding: .utf8) == "uno" && String(contentsOf: b, encoding: .utf8) == "due")
        // La seconda volta non crea doppioni.
        let again = try await FolderPlan.make([(a, day), (b, day)], in: output)
        #expect(again.copies.isEmpty && again.present == 2)
    }

    @Test func companionsStayTogether() async throws {
        let photo = try file("a/IMG_1.HEIC", "foto"), live = try file("a/IMG_1.MOV", "video"), other = try file("a/IMG_10.jpg", "altra")
        try file("a/IMG_1.xmp", "dati"); try file("a/IMG_1.HEIC.xmp", "dati2")
        try file("ordinate/2026/2026-05-16/IMG_1.MOV", "diverso")
        // Il video ha la data del giorno dopo, ma segue la sua foto.
        let plan = try await FolderPlan.make([(live, date("2026:05:17 00:10:00")), (photo, date("2026:05:16 23:50:00")), (other, date("2026:05:17 09:00:00"))], in: output)
        _ = await plan.run { _ in }
        #expect(found() == ["2026/2026-05-16/IMG_1 2.HEIC", "2026/2026-05-16/IMG_1 2.HEIC.xmp", "2026/2026-05-16/IMG_1 2.MOV", "2026/2026-05-16/IMG_1 2.xmp", "2026/2026-05-16/IMG_1.MOV", "2026/2026-05-17/IMG_10.jpg"])
        #expect(text("2026/2026-05-16/IMG_1.MOV") == "diverso")
    }

    @Test func neverOverwritesLateArrivals() async throws {
        let photo = try file("a/alba.jpg", "uno")
        let plan = try await FolderPlan.make([(photo, date("2026:05:16 06:12:00"))], in: output)
        try file("ordinate/2026/2026-05-16/alba.jpg", "arrivato dopo")
        let result = await plan.run { _ in }
        #expect(result.copied == 0 && result.failures.count == 1)
        #expect(text("2026/2026-05-16/alba.jpg") == "arrivato dopo")
    }
}
