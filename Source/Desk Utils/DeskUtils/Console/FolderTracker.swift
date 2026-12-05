import Foundation
import CryptoKit
import Darwin

class FolderTracker: @unchecked Sendable {

    // MARK: - Types

    /// Once this many entries at the front of the pending queue have been processed,
    /// they're dropped in one bulk shift instead of being kept around for the rest of the scan.
    private static let scanQueueCompactionThreshold = 1000

    /// Wall-clock cadence for persisting scan state as a crash/force-quit resume
    /// safety net, decoupled from `scanQueueCompactionThreshold`'s unrelated purpose
    /// of bounding the pending queue's memory footprint.
    private static let persistenceInterval: TimeInterval = 5.0

    private static let maxReportedDepth = 6
    private static let directoryFilterVersion = 1

    private struct Checkpoint: Codable {
        let tree: FolderScan
        let pendingPaths: [String]
        let directoryFilterVersion: Int?
    }

    private struct SavedQueue: Codable {
        let treeDigest: String
        let pendingPaths: [String]
    }

    private static let persistenceDirectory: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return base.appendingPathComponent("DeskUtils/FolderTracker", isDirectory: true)
    }()
    private static let queueFilename = "scanningFolders.json"
    private static let treeFilename = "scannedFolders.json"

    // MARK: - Properties

    private let workerQueue = DispatchQueue(label: "FolderTracker.worker", qos: .utility)
    
    private let fileManager = FileManager.default
    private let requestLock = NSLock()
    private var currentRequest: Int?

    private func setRequest(_ request: Int?) {
        requestLock.lock()
        defer { requestLock.unlock() }
        currentRequest = request
    }

    private func isCurrent(_ request: Int) -> Bool {
        requestLock.lock()
        defer { requestLock.unlock() }
        return currentRequest == request
    }

    private let ignoreFolderPaths: Set<String> = ["/dev", "/cores", "/Volumes", "/System/Volumes"]
    private let ignoreFolderNames = [".nofollow", ".resolve", ".vol", ".Spotlight-V100", ".Trashes", ".TemporaryItems", ".fseventsd", ".DocumentRevisions-V100"]
    private let ignoreFileNames = [".DS_Store", ".VolumeIcon.icns", ".apdisk", ".localized"]

    func scan(
        root: FolderItem,
        request: Int,
        useCompletedSnapshot: Bool,
        onReport: @escaping @Sendable (FolderItem) -> Void,
        onComplete: @escaping @Sendable (FolderItem) -> Void
    ) {
        setRequest(request)
        workerQueue.async {
            guard self.isCurrent(request) else { return }

            let directory = self.checkpointDirectory(for: root.path)
            let checkpoint = self.loadCheckpoint(for: root.path, in: directory)
            if useCompletedSnapshot, let checkpoint, checkpoint.pendingPaths.isEmpty {
                if self.isCurrent(request) {
                    onComplete(self.snapshot(of: checkpoint.tree, root: root))
                }
                return
            }

            let tree: FolderScan
            var pendingPaths: [String]
            if let checkpoint, !checkpoint.pendingPaths.isEmpty {
                tree = checkpoint.tree
                pendingPaths = checkpoint.pendingPaths
            } else {
                tree = FolderScan(name: root.name, path: root.path)
                pendingPaths = [root.path]
            }

            let rootPrefix = root.path == "/" ? "/" : root.path + "/"
            var lastReportTime = Date()
            var lastPersistTime = Date()
            var currentIndex = 0

            while currentIndex < pendingPaths.count && self.isCurrent(request) {
                autoreleasepool {
                    if Date().timeIntervalSince(lastReportTime) >= 1.0 {
                        onReport(self.snapshot(of: tree, root: root))
                        lastReportTime = Date()
                    }

                    let folderPath = pendingPaths[currentIndex]
                    currentIndex += 1
                    let result = self.scanDirectory(folderPath)

                    for subfolder in result.folders {
                        let components = subfolder.dropFirst(rootPrefix.count).split(separator: "/")
                        if components.count <= Self.maxReportedDepth {
                            self.insertFolder(components, in: tree)
                        }
                    }
                    pendingPaths.append(contentsOf: result.folders)

                    let components = folderPath == root.path
                        ? []
                        : folderPath.dropFirst(rootPrefix.count).split(separator: "/")
                    self.propagateSize(result.fileSize, fileCount: result.fileCount, along: components, in: tree)

                    if currentIndex >= Self.scanQueueCompactionThreshold {
                        pendingPaths = Array(pendingPaths[currentIndex...])
                        currentIndex = 0
                        if Date().timeIntervalSince(lastPersistTime) >= Self.persistenceInterval {
                            self.persist(tree, pendingPaths: pendingPaths, in: directory)
                            lastPersistTime = Date()
                        }
                    }
                }
            }

            self.persist(tree, pendingPaths: Array(pendingPaths[currentIndex...]), in: directory)
            guard self.isCurrent(request) else { return }
            let finalSnapshot = self.snapshot(of: tree, root: root)
            onReport(finalSnapshot)
            onComplete(finalSnapshot)
        }
    }

    func stop() {
        setRequest(nil)
    }

    private func snapshot(of tree: FolderScan, root: FolderItem) -> FolderItem {
        let snapshot = tree.toFolderItem(maxDepth: Self.maxReportedDepth)
        return FolderItem(
            name: root.name,
            path: root.path,
            sizeBytes: snapshot.sizeBytes,
            childs: snapshot.childs,
            fileCount: snapshot.fileCount
        )
    }

    private func digest(of data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    private func checkpointDirectory(for path: String) -> URL {
        if path == "/" {
            return Self.persistenceDirectory.appendingPathComponent("root", isDirectory: true)
        }

        let key = escapedKey(for: path.lowercased().replacingOccurrences(of: " ", with: "-"))
        let fallback = hashedDirectory(for: path)
        guard key != "root", key.utf8.count <= 240,
              !fileManager.fileExists(atPath: fallback.path) else { return fallback }

        let directory = Self.persistenceDirectory.appendingPathComponent(key, isDirectory: true)
        let treeURL = directory.appendingPathComponent(Self.treeFilename)
        if let data = try? Data(contentsOf: treeURL),
           let tree = try? JSONDecoder().decode(FolderScan.self, from: data),
           tree.path != path {
            return fallback
        }
        return directory
    }

    private func escapedKey(for path: String) -> String {
        path.split(separator: "/").map { component in
            component.utf8.map { byte in
                switch byte {
                case 45, 48...57, 97...122:
                    return String(UnicodeScalar(byte))
                default:
                    return String(format: "%%%02x", byte)
                }
            }.joined()
        }.joined(separator: "_")
    }

    private func hashedDirectory(for path: String) -> URL {
        Self.persistenceDirectory.appendingPathComponent("~" + digest(of: Data(path.utf8)), isDirectory: true)
    }

    private func persist(_ tree: FolderScan, pendingPaths: [String], in directory: URL) {
        let encoder = JSONEncoder()
        do {
            let treeData = try encoder.encode(tree)
            let queue = SavedQueue(treeDigest: digest(of: treeData), pendingPaths: pendingPaths)
            let queueData = try encoder.encode(queue)
            try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
            try treeData.write(to: directory.appendingPathComponent(Self.treeFilename), options: .atomic)
            try queueData.write(to: directory.appendingPathComponent(Self.queueFilename), options: .atomic)
        } catch {
            // A mismatched pair is discarded on the next load.
        }
    }

    private func loadCheckpoint(for path: String, in directory: URL) -> (tree: FolderScan, pendingPaths: [String])? {
        if fileManager.fileExists(atPath: directory.path) {
            return loadSavedPair(for: path, in: directory)
        }

        if path != "/" {
            let previousKey = escapedKey(for: path)
            let previousDirectory = previousKey == "root" || previousKey.utf8.count > 240
                ? hashedDirectory(for: path)
                : Self.persistenceDirectory.appendingPathComponent(previousKey, isDirectory: true)
            if let previous = loadSavedPair(for: path, in: previousDirectory) {
                persist(previous.tree, pendingPaths: previous.pendingPaths, in: directory)
                return previous
            }
        }

        guard let legacy = loadLegacyCheckpoint(for: path) else { return nil }
        persist(legacy.tree, pendingPaths: legacy.pendingPaths, in: directory)
        return (legacy.tree, legacy.pendingPaths)
    }

    private func loadSavedPair(for path: String, in directory: URL) -> (tree: FolderScan, pendingPaths: [String])? {
        let decoder = JSONDecoder()
        guard let treeData = try? Data(contentsOf: directory.appendingPathComponent(Self.treeFilename)),
              let queueData = try? Data(contentsOf: directory.appendingPathComponent(Self.queueFilename)),
              let queue = try? decoder.decode(SavedQueue.self, from: queueData),
              queue.treeDigest == digest(of: treeData),
              let tree = try? decoder.decode(FolderScan.self, from: treeData),
              tree.path == path else { return nil }
        return (tree, queue.pendingPaths)
    }

    private func loadLegacyCheckpoint(for path: String) -> Checkpoint? {
        let decoder = JSONDecoder()
        let filename = digest(of: Data(path.utf8)) + ".json"
        let url = Self.persistenceDirectory.appendingPathComponent(filename)
        if let data = try? Data(contentsOf: url),
           let checkpoint = try? decoder.decode(Checkpoint.self, from: data),
           checkpoint.tree.path == path,
           path == "/" || checkpoint.directoryFilterVersion == Self.directoryFilterVersion {
            return checkpoint
        }

        guard path == "/",
              let scannedData = try? Data(contentsOf: Self.persistenceDirectory.appendingPathComponent(Self.treeFilename)),
              let scanningData = try? Data(contentsOf: Self.persistenceDirectory.appendingPathComponent(Self.queueFilename)),
              let trees = try? decoder.decode([String: FolderScan].self, from: scannedData),
              let tree = trees[path],
              let pendingPaths = try? decoder.decode([String].self, from: scanningData) else {
            return nil
        }
        return Checkpoint(tree: tree, pendingPaths: pendingPaths, directoryFilterVersion: nil)
    }

    private func scanDirectory(_ folder: String) -> (folders: [String], fileSize: Int64, fileCount: Int) {
        guard let entries = try? fileManager.contentsOfDirectory(atPath: folder) else {
            return ([], 0, 0)
        }

        var folders: [String] = []
        var fileSize: Int64 = 0
        var fileCount = 0
        
        for entry in entries {
            let fullPath = (folder as NSString).appendingPathComponent(entry)
            let attrs = try? fileManager.attributesOfItem(atPath: fullPath)

            var isDir: ObjCBool = false
            fileManager.fileExists(atPath: fullPath, isDirectory: &isDir)

            if isDir.boolValue {
                if let type = attrs?[.type] as? FileAttributeType, type != .typeDirectory {
                    continue
                }
                if ignoreFolderPaths.contains(fullPath) || ignoreFolderNames.contains(entry) {
                    continue
                }
                
                folders.append(fullPath)
            } else  {
                if let type = attrs?[.type] as? FileAttributeType, type != .typeRegular {
                    continue
                }
                if entry.hasPrefix("._") {
                    continue
                }
                if ignoreFileNames.contains(entry) {
                    continue
                }

                fileSize += (attrs?[.size] as? NSNumber)?.int64Value ?? 0
                fileCount += 1
            }
        }

        return (folders, fileSize, fileCount)
    }

    private func insertFolder(_ components: [Substring], in tree: FolderScan) {
        var node = tree
        for component in components {
            let name = String(component)
            if let child = node.childs[name] {
                node = child
            } else {
                let path = (node.path as NSString).appendingPathComponent(name)
                let child = FolderScan(name: name, path: path)
                node.childs[name] = child
                node = child
            }
        }
    }

    private func propagateSize(_ size: Int64, fileCount: Int, along components: [Substring], in tree: FolderScan) {
        tree.sizeBytes += size
        tree.fileCount += fileCount

        var node = tree
        for component in components {
            guard let child = node.childs[String(component)] else { break }
            child.sizeBytes += size
            child.fileCount += fileCount
            node = child
        }
    }
}
