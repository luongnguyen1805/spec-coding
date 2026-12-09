import CoreServices
import Darwin
import Foundation

struct FolderFill: Codable, Identifiable, Sendable {
    enum Source: Sendable, Equatable {
        case version
        case archive
    }

    var id: String { folder.path }
    let folder: URL
    let versionSource: URL
    let archiveSource: URL
}

actor FolderFillManager {
    private enum FillError: LocalizedError {
        case invalidSource
        case invalidDestination
        case duplicateDestination
        case missingRecord
        case destinationChanged
        case syncRequired
        case monitoringUnavailable
        case invalidVersion
        case downloadFailed
        case invalidArchive

        var errorDescription: String? {
            switch self {
            case .invalidSource: return "Enter an absolute file path, a file URL, or a direct HTTPS download link."
            case .invalidDestination: return "Choose an existing destination folder that can be replaced."
            case .duplicateDestination: return "This destination is already in Folder Fill."
            case .missingRecord: return "This folder is no longer saved in Folder Fill."
            case .destinationChanged: return "The destination changed during the update. Click Fill to try again."
            case .syncRequired: return "Sync the destination before filling it."
            case .monitoringUnavailable: return "Folder monitoring could not be restarted. Try confirming sync again."
            case .invalidVersion: return "Version files must contain a single number or dotted version such as 1.2.3."
            case .downloadFailed: return "The source did not return a direct download."
            case .invalidArchive: return "The archive could not be extracted as regular files and folders."
            }
        }
    }

    private struct Version: Comparable {
        let text: String
        private let parts: [String]

        init(_ data: Data) throws {
            guard let text = String(data: data, encoding: .utf8)?
                .trimmingCharacters(in: .whitespacesAndNewlines) else { throw FillError.invalidVersion }
            let components = text.split(separator: ".", omittingEmptySubsequences: false)
            guard !components.isEmpty, components.allSatisfy({ part in
                !part.isEmpty && part.utf8.allSatisfy { (48...57).contains($0) }
            }) else { throw FillError.invalidVersion }

            self.text = text
            parts = components.map { part in
                let digits = part.drop(while: { $0 == "0" })
                return digits.isEmpty ? "0" : String(digits)
            }
        }

        private func compare(to other: Self) -> ComparisonResult {
            for index in 0..<max(parts.count, other.parts.count) {
                let lhs = index < parts.count ? parts[index] : "0"
                let rhs = index < other.parts.count ? other.parts[index] : "0"
                if lhs.count != rhs.count { return lhs.count < rhs.count ? .orderedAscending : .orderedDescending }
                if lhs != rhs { return lhs < rhs ? .orderedAscending : .orderedDescending }
            }
            return .orderedSame
        }

        static func < (lhs: Self, rhs: Self) -> Bool { lhs.compare(to: rhs) == .orderedAscending }
        static func == (lhs: Self, rhs: Self) -> Bool { lhs.compare(to: rhs) == .orderedSame }
    }

    private let fileManager = FileManager.default
    private var watches: [FolderFill.ID: FolderFillWatch] = [:]

    func foldersRequiringSync() -> Set<FolderFill.ID> {
        Set(watches.compactMap { id, watch in watch.requiresSync ? id : nil })
    }

    func confirmSync(_ entry: FolderFill, onChange: @escaping @Sendable () -> Void) throws {
        guard let watch = watches[entry.id] else { return }
        _ = try destinationInfo(entry.folder)
        if watch.acknowledgeChanges() { return }

        let replacement = FolderFillWatch(folder: entry.folder, onChange: onChange)
        guard replacement.isRunning else { throw FillError.monitoringUnavailable }
        watches[entry.id] = replacement
    }

    private func requireSynced(_ id: FolderFill.ID) throws {
        guard let watch = watches[id] else { return }
        watch.flush()
        if watch.requiresSync { throw FillError.syncRequired }
    }

    private var storageURL: URL {
        fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("DeskUtils/fills.json")
    }

    func load() throws -> [FolderFill] {
        do {
            return try JSONDecoder().decode([FolderFill].self, from: Data(contentsOf: storageURL))
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile || error.code == .fileNoSuchFile {
            return []
        }
    }

    func add(folder: URL, versionSource: String, archiveSource: String) throws -> [FolderFill] {
        let folder = folder.resolvingSymlinksInPath().standardizedFileURL
        _ = try destinationInfo(folder)
        let fill = FolderFill(
            folder: folder,
            versionSource: try sourceURL(versionSource),
            archiveSource: try sourceURL(archiveSource)
        )
        var fills = try load()
        guard !fills.contains(where: { $0.id == fill.id }) else { throw FillError.duplicateDestination }
        if let identifier = try folder.resourceValues(forKeys: [.fileResourceIdentifierKey]).fileResourceIdentifier {
            for existing in fills {
                let existingIdentifier = try? existing.folder
                    .resourceValues(forKeys: [.fileResourceIdentifierKey]).fileResourceIdentifier
                if existingIdentifier?.isEqual(identifier) == true {
                    throw FillError.duplicateDestination
                }
            }
        }
        fills.append(fill)
        try save(fills)
        return fills
    }

    func updateSource(id: FolderFill.ID, source: FolderFill.Source, value: String) throws -> [FolderFill] {
        var fills = try load()
        guard let index = fills.firstIndex(where: { $0.id == id }) else { throw FillError.missingRecord }
        let url = try sourceURL(value)
        let current = fills[index]
        fills[index] = FolderFill(
            folder: current.folder,
            versionSource: source == .version ? url : current.versionSource,
            archiveSource: source == .archive ? url : current.archiveSource
        )
        try save(fills)
        return fills
    }

    func remove(id: FolderFill.ID) throws -> [FolderFill] {
        var fills = try load()
        guard let index = fills.firstIndex(where: { $0.id == id }) else { throw FillError.missingRecord }
        fills.remove(at: index)
        try save(fills)
        watches.removeValue(forKey: id)
        return fills
    }

    private func save(_ fills: [FolderFill]) throws {
        try fileManager.createDirectory(at: storageURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(fills).write(to: storageURL, options: .atomic)
    }

    func fill(_ entry: FolderFill, onChange: @escaping @Sendable () -> Void) async throws -> String {
        try requireSynced(entry.id)
        let destination = entry.folder
        let original = try destinationInfo(destination)
        let remote = try await withSourceFile(entry.versionSource) { try self.readVersion(at: $0) }
        let installed = try installedVersion(in: destination)
        if let installed, remote <= installed {
            return "Up to date at version \(installed.text)."
        }

        let staging = destination.deletingLastPathComponent()
            .appendingPathComponent(".deskutils-fill-\(UUID().uuidString)", isDirectory: true)
        try fileManager.createDirectory(at: staging, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        var cleanUpStaging = true
        defer {
            if cleanUpStaging { try? fileManager.removeItem(at: staging) }
        }

        try await withSourceFile(entry.archiveSource) { archive in
            try await self.extract(archive, into: staging)
        }
        try validateExtractedFiles(in: staging)
        try Data((remote.text + "\n").utf8)
            .write(to: staging.appendingPathComponent("VERSION"), options: .atomic)

        let current = try destinationInfo(destination)
        guard let originalID = original[.systemFileNumber] as? NSNumber,
              let originalDevice = original[.systemNumber] as? NSNumber,
              originalID == (current[.systemFileNumber] as? NSNumber),
              originalDevice == (current[.systemNumber] as? NSNumber),
              installed == (try installedVersion(in: destination)) else { throw FillError.destinationChanged }
        if let permissions = current[.posixPermissions] as? NSNumber {
            try fileManager.setAttributes([.posixPermissions: permissions.intValue & 0o777], ofItemAtPath: staging.path)
        }

        try requireSynced(entry.id)
        let result = staging.path.withCString { stagedPath in
            destination.path.withCString { destinationPath in
                renameatx_np(AT_FDCWD, stagedPath, AT_FDCWD, destinationPath, UInt32(RENAME_SWAP))
            }
        }
        guard result == 0 else {
            throw NSError(domain: NSPOSIXErrorDomain, code: Int(errno), userInfo: [NSFilePathErrorKey: destination.path])
        }

        // The staging path now holds the old destination.
        cleanUpStaging = false
        watches[entry.id] = FolderFillWatch(folder: destination, onChange: onChange)
        do {
            try fileManager.removeItem(at: staging)
            return "Updated to version \(remote.text)."
        } catch {
            return "Updated to version \(remote.text). Some previous contents remain at \(staging.path)."
        }
    }

    private func destinationInfo(_ folder: URL) throws -> [FileAttributeKey: Any] {
        let path = folder.path
        let lowercasePath = path.lowercased()
        let ancestorPrefix = lowercasePath.hasSuffix("/") ? lowercasePath : lowercasePath + "/"
        let home = fileManager.homeDirectoryForCurrentUser.resolvingSymlinksInPath().path.lowercased()
        let support = storageURL.deletingLastPathComponent().resolvingSymlinksInPath().path.lowercased()
        let values = try folder.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey, .isVolumeKey])
        guard folder.isFileURL, path.hasPrefix("/"),
              values.isDirectory == true, values.isSymbolicLink != true, values.isVolume != true,
              folder.resolvingSymlinksInPath().standardizedFileURL.path == path,
              lowercasePath != home, !home.hasPrefix(ancestorPrefix),
              lowercasePath != support, !support.hasPrefix(ancestorPrefix) else {
            throw FillError.invalidDestination
        }
        return try fileManager.attributesOfItem(atPath: path)
    }

    private func sourceURL(_ text: String) throws -> URL {
        let source = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if source.hasPrefix("/") {
            return URL(fileURLWithPath: source).standardizedFileURL
        }
        if let url = URL(string: source) {
            if url.isFileURL, url.path.hasPrefix("/"), url.host == nil || url.host == "" || url.host == "localhost" {
                return url.standardizedFileURL
            }
            if url.scheme?.lowercased() == "https", url.host != nil, url.user == nil, url.password == nil {
                return url
            }
        }
        throw FillError.invalidSource
    }

    private func withSourceFile<Result>(_ url: URL, use: (URL) async throws -> Result) async throws -> Result {
        if url.isFileURL {
            let file = url.resolvingSymlinksInPath()
            guard try file.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true else {
                throw FillError.invalidSource
            }
            return try await use(file)
        }
        let (file, response) = try await URLSession.shared.download(from: googleDriveDownloadURL(for: url) ?? url)
        defer { try? fileManager.removeItem(at: file) }
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
              http.url?.scheme?.lowercased() == "https" else { throw FillError.downloadFailed }
        return try await use(file)
    }

    private func googleDriveDownloadURL(for url: URL) -> URL? {
        guard let source = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let host = source.host?.lowercased() else { return nil }
        let path = source.path.split(separator: "/")
        let query = source.queryItems ?? []
        let id: String?

        switch host {
        case "drive.google.com":
            if path.count >= 3, path[0] == "file", path[1] == "d" {
                id = String(path[2])
            } else if source.path == "/open" || source.path == "/uc" {
                id = query.first { $0.name == "id" }?.value
            } else {
                return nil
            }
        case "drive.usercontent.google.com" where source.path == "/download":
            id = query.first { $0.name == "id" }?.value
        default:
            return nil
        }

        guard let id, !id.isEmpty else { return nil }
        var download = URLComponents()
        download.scheme = "https"
        download.host = "drive.usercontent.google.com"
        download.path = "/download"
        download.queryItems = [
            URLQueryItem(name: "export", value: "download"),
            URLQueryItem(name: "id", value: id),
            URLQueryItem(name: "confirm", value: "t")
        ]
        if let resourceKey = query.first(where: { $0.name == "resourcekey" }) {
            download.queryItems?.append(resourceKey)
        }
        return download.url
    }

    private func installedVersion(in folder: URL) throws -> Version? {
        let file = folder.appendingPathComponent("VERSION")
        do {
            let attributes = try fileManager.attributesOfItem(atPath: file.path)
            guard attributes[.type] as? FileAttributeType == .typeRegular else { throw FillError.invalidVersion }
            return try readVersion(at: file)
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile || error.code == .fileNoSuchFile {
            return nil
        }
    }

    private func readVersion(at file: URL) throws -> Version {
        let handle = try FileHandle(forReadingFrom: file)
        defer { try? handle.close() }
        let data = try handle.read(upToCount: 4097) ?? Data()
        guard data.count <= 4096 else { throw FillError.invalidVersion }
        return try Version(data)
    }

    private func extract(_ archive: URL, into staging: URL) async throws {
        let status: Int32 = try await withCheckedThrowingContinuation { continuation in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/tar")
            process.arguments = ["-x", "--no-same-owner", "--no-same-permissions", "--no-xattrs",
                                 "--no-acls", "--no-fflags", "--no-mac-metadata",
                                 "-f", archive.path, "-C", staging.path]
            process.standardInput = FileHandle.nullDevice
            process.standardOutput = FileHandle.nullDevice
            process.standardError = FileHandle.nullDevice
            process.terminationHandler = { continuation.resume(returning: $0.terminationStatus) }
            do {
                try process.run()
            } catch {
                continuation.resume(throwing: error)
            }
        }
        guard status == 0 else { throw FillError.invalidArchive }
    }

    private func validateExtractedFiles(in staging: URL) throws {
        let keys: Set<URLResourceKey> = [.isDirectoryKey, .isRegularFileKey, .isSymbolicLinkKey]
        var enumerationError: Error?
        guard let files = fileManager.enumerator(at: staging, includingPropertiesForKeys: Array(keys), errorHandler: { _, error in
            enumerationError = error
            return false
        }) else { throw FillError.invalidArchive }
        for case let file as URL in files {
            let values = try file.resourceValues(forKeys: keys)
            guard values.isSymbolicLink != true, values.isDirectory == true || values.isRegularFile == true else {
                throw FillError.invalidArchive
            }
        }
        if let enumerationError { throw enumerationError }
    }
}

private final class FolderFillWatch {
    private final class EventRecord {
        private enum State {
            case clean, changed, interrupted
        }

        private let lock = NSLock()
        private var state = State.clean
        private let onChange: @Sendable () -> Void

        init(onChange: @escaping @Sendable () -> Void) {
            self.onChange = onChange
        }

        var requiresSync: Bool {
            lock.withLock { state != .clean }
        }

        func acknowledgeChanges() -> Bool {
            lock.withLock {
                guard state != .interrupted else { return false }
                state = .clean
                return true
            }
        }

        func receive(_ flags: UnsafePointer<FSEventStreamEventFlags>, count: Int) {
            let historyDone = FSEventStreamEventFlags(kFSEventStreamEventFlagHistoryDone)
            let interruptions = FSEventStreamEventFlags(
                kFSEventStreamEventFlagMustScanSubDirs | kFSEventStreamEventFlagUserDropped |
                kFSEventStreamEventFlagKernelDropped | kFSEventStreamEventFlagEventIdsWrapped |
                kFSEventStreamEventFlagRootChanged | kFSEventStreamEventFlagUnmount
            )
            let changed = lock.withLock {
                let previous = state
                for index in 0..<count {
                    let event = flags[index]
                    if event & interruptions != 0 {
                        state = .interrupted
                        break
                    }
                    if event != historyDone, state == .clean {
                        state = .changed
                    }
                }
                return previous != state
            }
            if changed { onChange() }
        }
    }

    private let record: EventRecord
    private var stream: FSEventStreamRef?

    init(folder: URL, onChange: @escaping @Sendable () -> Void) {
        record = EventRecord(onChange: onChange)
        var context = FSEventStreamContext(
            version: 0,
            info: Unmanaged.passUnretained(record).toOpaque(),
            retain: { info in
                guard let info else { return nil }
                return UnsafeRawPointer(Unmanaged<EventRecord>.fromOpaque(info).retain().toOpaque())
            },
            release: { info in
                if let info { Unmanaged<EventRecord>.fromOpaque(info).release() }
            },
            copyDescription: nil
        )
        let flags = FSEventStreamCreateFlags(
            kFSEventStreamCreateFlagFileEvents | kFSEventStreamCreateFlagWatchRoot |
            kFSEventStreamCreateFlagNoDefer
        )
        guard let stream = FSEventStreamCreate(
            nil,
            { _, info, count, _, flags, _ in
                let eventFlags: UnsafePointer<FSEventStreamEventFlags>? = flags
                guard let info, let eventFlags else { return }
                Unmanaged<EventRecord>.fromOpaque(info).takeUnretainedValue().receive(eventFlags, count: count)
            },
            &context, [folder.path] as CFArray, FSEventStreamEventId(kFSEventStreamEventIdSinceNow), 0.2, flags
        ) else { return }

        FSEventStreamSetDispatchQueue(stream, DispatchQueue(label: "DeskUtils.FolderFill.FSEvents"))
        guard FSEventStreamStart(stream) else {
            FSEventStreamInvalidate(stream)
            FSEventStreamRelease(stream)
            return
        }
        self.stream = stream
    }

    deinit {
        if let stream {
            FSEventStreamStop(stream)
            FSEventStreamInvalidate(stream)
            FSEventStreamRelease(stream)
        }
    }

    var isRunning: Bool { stream != nil }
    var requiresSync: Bool { !isRunning || record.requiresSync }

    func flush() {
        if let stream { FSEventStreamFlushSync(stream) }
    }

    func acknowledgeChanges() -> Bool {
        flush()
        return isRunning && record.acknowledgeChanges()
    }
}
