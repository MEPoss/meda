import Testing
@testable import MedaCore

struct CameraRollTests {
    @Test func filesOfOneShotStayTogether() {
        let names = ["IMG_1.AAE", "IMG_E1.JPG", "IMG_1.MOV", "IMG_1.HEIC", "IMG_2.MOV"]
        let shots = CameraRoll.shots(names.map { .init(folder: "100APPLE", name: $0) })
        #expect(shots.map { $0.map(\.name) } == [["IMG_1.HEIC", "IMG_1.MOV", "IMG_1_edited.JPG"], ["IMG_2.MOV"]])
    }

    @Test func sameNameInAnotherFolderIsAnotherShot() {
        let shots = CameraRoll.shots([.init(folder: "100APPLE", name: "IMG_1.HEIC"), .init(folder: "101APPLE", name: "IMG_1.HEIC")])
        #expect(shots.count == 2)
    }

    @Test func editedVersionsTakeTheOriginalName() {
        let files: [CameraRoll.File] = [
            .init(folder: "a", name: "ABCD1.HEIC", original: "IMG_7.HEIC"),
            .init(folder: "a", name: "ABCD1.AAE", original: "Adjustments.plist"),
            .init(folder: "a", name: "IMG_E2.JPG", original: "FullSizeRender.jpg"),
            .init(folder: "a", name: "IMG_2.HEIC"),
            .init(folder: "a", name: "IMG_E3.JPG", original: "FullSizeRender.jpg"),
            .init(folder: "a", name: "IMG_3.HEIC"),
        ]
        #expect(CameraRoll.shots(files).map { $0.map(\.name) } == [["IMG_7.HEIC"], ["IMG_2.HEIC", "IMG_2_edited.JPG"], ["IMG_3.HEIC", "IMG_3_edited.JPG"]])
    }
}
