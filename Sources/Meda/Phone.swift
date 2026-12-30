import AppKit
@preconcurrency import ImageCaptureCore
import MedaCore

/// Unico punto che parla con l'iPhone collegato. Dal telefono si legge soltanto: niente viene cancellato o cambiato.
@Observable
final class Phone: NSObject {
    struct Shot: Identifiable {
        let id: String
        let date: Date?
        let files: [(file: ICCameraFile, name: String)]
        var name: String { files[0].name }
        var isVideo: Bool { Photo.videoTypes.contains((name as NSString).pathExtension.lowercased()) }
        var isLive: Bool { !isVideo && files.contains { Photo.videoTypes.contains(($0.name as NSString).pathExtension.lowercased()) } }
    }

    private(set) var name: String?
    private(set) var isLocked = false
    private(set) var usesCloud = false
    private(set) var percent = 0
    /// `nil` finché il rullino non è stato letto tutto.
    private(set) var shots: [Shot]?
    private(set) var problem: String?
    private(set) var thumbnails: [String: NSImage] = [:]

    @ObservationIgnored private var browser: ICDeviceBrowser?
    @ObservationIgnored private var camera: ICCameraDevice?
    @ObservationIgnored private var asked: Set<String> = []

    func start() {
        guard browser == nil else { return }
        let browser = ICDeviceBrowser()
        browser.delegate = self
        browser.browsedDeviceTypeMask = ICDeviceTypeMask(rawValue: ICDeviceTypeMask.camera.rawValue | ICDeviceLocationTypeMask.local.rawValue)!
        self.browser = browser
        browser.start()
    }

    private func look() {
        let devices = (browser?.devices ?? []).compactMap { $0 as? ICCameraDevice }
        if let camera, devices.contains(camera) { return }
        camera = devices.first { ["iPhone", "iPad"].contains($0.productKind) }
        name = camera?.name
        shots = nil
        problem = nil
        thumbnails = [:]
        asked = []
        percent = 0
        guard let camera else { return }
        camera.delegate = self
        camera.mediaPresentation = .originalAssets
        camera.requestOpenSession()
        refresh()
    }

    private func refresh() {
        guard let camera else { return }
        isLocked = camera.isAccessRestrictedAppleDevice
        usesCloud = camera.iCloudPhotosEnabled
        percent = Int(camera.contentCatalogPercentCompleted)
    }

    private func read() {
        guard let camera else { return }
        refresh()
        var files: [ICCameraFile] = [], seen: Set<ObjectIdentifier> = []
        func add(_ item: ICCameraItem?) {
            guard let file = item as? ICCameraFile, seen.insert(ObjectIdentifier(file)).inserted else { return }
            files.append(file)
            add(file.pairedRawImage)
            file.sidecarFiles?.forEach(add)
        }
        camera.mediaFiles?.forEach(add)
        let listed = files.map { CameraRoll.File(folder: $0.parentFolder?.name ?? "", name: $0.name ?? $0.originalFilename ?? "senza nome", original: $0.originalFilename) }
        shots = CameraRoll.shots(listed).map { members in
            let main = files[members[0].index]
            return Shot(id: "\(main.parentFolder?.name ?? "")/\(members[0].name)",
                        date: main.exifCreationDate ?? main.creationDate ?? main.fileCreationDate,
                        files: members.map { (files[$0.index], $0.name) })
        }
        .sorted { ($0.date ?? .distantPast, $0.id) > ($1.date ?? .distantPast, $1.id) }
    }

    /// La miniatura arriva quando lo scatto compare a schermo.
    func loadThumbnail(_ shot: Shot) {
        guard asked.insert(shot.id).inserted else { return }
        let id = shot.id
        shot.files[0].file.requestThumbnailData(options: [.imageSourceThumbnailMaxPixelSize: 320]) { @Sendable data, _ in
            guard let data else { return }
            Task { @MainActor in self.thumbnails[id] = NSImage(data: data) }
        }
    }

    /// Scarica i file di uno scatto in `folder`. Il primo è quello principale.
    func export(_ shot: Shot, into folder: URL) async throws -> [URL] {
        var result: [URL] = []
        for (file, name) in shot.files {
            let url = folder.appending(path: name)
            guard !FileManager.default.fileExists(atPath: url.path) else { continue }
            try await withCheckedThrowingContinuation { (done: CheckedContinuation<Void, Error>) in
                file.requestDownload(options: [.downloadsDirectoryURL: folder, .saveAsFilename: name]) { @Sendable _, error in
                    if let error { done.resume(throwing: error) } else { done.resume() }
                }
            }
            result.append(url.standardizedFileURL)
        }
        return result
    }
}

// Le chiamate di ImageCaptureCore possono arrivare da fuori il thread principale: qui ci si torna sempre.
extension Phone: ICDeviceBrowserDelegate, ICCameraDeviceDelegate {
    private nonisolated func onMain(_ work: @escaping @MainActor (Phone) -> Void) {
        Task { @MainActor in work(self) }
    }

    nonisolated func deviceBrowser(_ browser: ICDeviceBrowser, didAdd device: ICDevice, moreComing: Bool) { onMain { $0.look() } }
    nonisolated func deviceBrowser(_ browser: ICDeviceBrowser, didRemove device: ICDevice, moreGoing: Bool) { onMain { $0.look() } }
    nonisolated func didRemove(_ device: ICDevice) { onMain { $0.look() } }
    nonisolated func device(_ device: ICDevice, didOpenSessionWithError error: Error?) {
        let text = error?.localizedDescription
        onMain { phone in
            phone.refresh()
            if let text, !phone.isLocked { phone.problem = text }
        }
    }
    nonisolated func device(_ device: ICDevice, didCloseSessionWithError error: Error?) {}
    nonisolated func deviceDidBecomeReady(withCompleteContentCatalog device: ICCameraDevice) { onMain { $0.read() } }
    nonisolated func cameraDeviceDidRemoveAccessRestriction(_ device: ICDevice) {
        onMain { phone in
            phone.problem = nil
            phone.refresh()
            if phone.camera?.hasOpenSession == false { phone.camera?.requestOpenSession() }
        }
    }
    nonisolated func cameraDeviceDidEnableAccessRestriction(_ device: ICDevice) { onMain { $0.refresh() } }
    nonisolated func cameraDevice(_ camera: ICCameraDevice, didAdd items: [ICCameraItem]) { onMain { $0.refresh() } }
    nonisolated func cameraDevice(_ camera: ICCameraDevice, didRemove items: [ICCameraItem]) {}
    nonisolated func cameraDevice(_ camera: ICCameraDevice, didReceiveThumbnail thumbnail: CGImage?, for item: ICCameraItem, error: Error?) {}
    nonisolated func cameraDevice(_ camera: ICCameraDevice, didReceiveMetadata metadata: [AnyHashable: Any]?, for item: ICCameraItem, error: Error?) {}
    nonisolated func cameraDevice(_ camera: ICCameraDevice, didRenameItems items: [ICCameraItem]) {}
    nonisolated func cameraDeviceDidChangeCapability(_ camera: ICCameraDevice) {}
    nonisolated func cameraDevice(_ camera: ICCameraDevice, didReceivePTPEvent eventData: Data) {}
}
