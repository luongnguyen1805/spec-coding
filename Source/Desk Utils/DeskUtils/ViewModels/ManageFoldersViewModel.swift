import Foundation
import Combine

@MainActor
class ManageFoldersViewModel: ObservableObject {
    private static let subFoldersMaxDepth = 3
    private static let macRoot = FolderItem(name: "Mac", path: "/")
    private static let customRootsKey = "FolderManager.customRootPaths"

    @Published private(set) var isScanning = false
    @Published private(set) var topFolders: [FolderItem]
    @Published private(set) var selectedRootPath = "/"
    @Published private(set) var bigFolders: [FolderItem] = []
    @Published var selectedBigFolder: FolderItem? {
        didSet { refreshSubFolders() }
    }
    @Published private(set) var subFolders: [FolderItem] = []

    var selectedTopFolder: FolderItem? {
        topFolders.first { $0.id == selectedRootPath }
    }

    private var snapshots: [String: FolderItem] = [:]
    private let folderManager = FolderManager()
    private var scanRequest = 0

    init() {
        let paths = UserDefaults.standard.stringArray(forKey: Self.customRootsKey) ?? []
        topFolders = [Self.macRoot] + paths.map { path in
            FolderItem(name: URL(fileURLWithPath: path).lastPathComponent, path: path)
        }
    }

    func addRoot(_ url: URL) {
        let folder = url.resolvingSymlinksInPath().standardizedFileURL
        let path = folder.path
        if !topFolders.contains(where: { $0.id == path }) {
            topFolders.append(FolderItem(name: folder.lastPathComponent, path: path))
            saveCustomRoots()
        }
        selectRoot(path)
    }

    func removeRoot(_ path: String) {
        guard path != Self.macRoot.id,
              let index = topFolders.firstIndex(where: { $0.id == path }) else { return }

        topFolders.remove(at: index)
        snapshots.removeValue(forKey: path)
        saveCustomRoots()
        if selectedRootPath == path {
            selectRoot(Self.macRoot.id)
        }
    }

    func selectRoot(_ path: String) {
        guard topFolders.contains(where: { $0.id == path }) else { return }
        guard path != selectedRootPath || !isScanning else { return }
        if selectedRootPath != path {
            selectedRootPath = path
            selectedBigFolder = nil
            refreshBigFolders()
        }
        startScan(useCompletedSnapshot: true)
    }

    func handleAppear() {
        startScan(useCompletedSnapshot: true)
    }

    func startScan(useCompletedSnapshot: Bool = false) {
        guard let root = selectedTopFolder else { return }
        scanRequest += 1
        let request = scanRequest
        isScanning = true
        Task {
            await folderManager.startScanning(
                root: root,
                request: request,
                useCompletedSnapshot: useCompletedSnapshot,
                onReport: { [weak self] snapshot in
                    Task { @MainActor [weak self] in
                        self?.apply(snapshot, request: request, isComplete: false)
                    }
                },
                onComplete: { [weak self] snapshot in
                    Task { @MainActor [weak self] in
                        self?.apply(snapshot, request: request, isComplete: true)
                    }
                }
            )
        }
    }

    func stopScan() {
        scanRequest += 1
        let request = scanRequest
        isScanning = false
        Task {
            await folderManager.stopScanning(request: request)
        }
    }

    private func saveCustomRoots() {
        UserDefaults.standard.set(topFolders.dropFirst().map(\.path), forKey: Self.customRootsKey)
    }

    private func apply(_ snapshot: FolderItem, request: Int, isComplete: Bool) {
        guard request == scanRequest, isScanning, snapshot.id == selectedRootPath,
              let index = topFolders.firstIndex(where: { $0.id == snapshot.id }) else { return }
        snapshots[snapshot.id] = snapshot
        topFolders[index] = snapshot.cloned(maxDepth: 0)
        refreshBigFolders()
        if isComplete {
            isScanning = false
        }
    }

    private func refreshBigFolders() {
        guard let source = snapshots[selectedRootPath] else {
            bigFolders = []
            selectedBigFolder = nil
            return
        }

        bigFolders = source.sortedChilds.map { $0.cloned(maxDepth: 0) }
        selectedBigFolder = bigFolders.first { $0.id == selectedBigFolder?.id } ?? bigFolders.first
    }

    private func refreshSubFolders() {
        guard let selectedBigFolder,
              let source = snapshots[selectedRootPath]?.childs[selectedBigFolder.name] else {
            subFolders = []
            return
        }

        subFolders = source.sortedChilds.map { $0.cloned(maxDepth: Self.subFoldersMaxDepth) }
    }
}
