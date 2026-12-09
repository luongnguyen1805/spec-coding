import Combine
import Foundation

@MainActor
final class FolderFillViewModel: ObservableObject {
    @Published private(set) var fills: [FolderFill] = []
    @Published private(set) var isBusy = false
    @Published private(set) var status: String?
    @Published private(set) var error: String?
    @Published private(set) var foldersRequiringSync: Set<FolderFill.ID> = []

    private let manager = FolderFillManager()

    func load() async {
        guard !isBusy else { return }
        isBusy = true
        defer { isBusy = false }
        error = nil
        status = nil
        do {
            fills = try await manager.load()
        } catch {
            self.error = error.localizedDescription
        }
    }

    func add(folder: URL, versionSource: String, archiveSource: String) async -> Bool {
        guard !isBusy else { return false }
        isBusy = true
        defer { isBusy = false }
        error = nil
        status = nil
        do {
            fills = try await manager.add(folder: folder, versionSource: versionSource, archiveSource: archiveSource)
            return true
        } catch {
            self.error = error.localizedDescription
            return false
        }
    }

    func updateSource(id: FolderFill.ID, source: FolderFill.Source, value: String) async -> Bool {
        guard !isBusy else { return false }
        isBusy = true
        defer { isBusy = false }
        clearFeedback()
        do {
            fills = try await manager.updateSource(id: id, source: source, value: value)
            return true
        } catch {
            self.error = error.localizedDescription
            return false
        }
    }

    func remove(id: FolderFill.ID) async -> Bool {
        guard !isBusy else { return false }
        isBusy = true
        defer { isBusy = false }
        clearFeedback()
        do {
            fills = try await manager.remove(id: id)
            await refreshWatchStatus()
            return true
        } catch {
            self.error = error.localizedDescription
            return false
        }
    }

    func fill(id: FolderFill.ID) async {
        guard !isBusy, !foldersRequiringSync.contains(id),
              let entry = fills.first(where: { $0.id == id }) else { return }
        isBusy = true
        defer { isBusy = false }
        error = nil
        status = "Checking \(entry.folder.lastPathComponent)…"
        do {
            status = try await manager.fill(entry, onChange: watchNotification)
        } catch {
            status = nil
            self.error = error.localizedDescription
        }
        await refreshWatchStatus()
    }

    func confirmSync(id: FolderFill.ID) async {
        guard !isBusy, let entry = fills.first(where: { $0.id == id }) else { return }
        isBusy = true
        defer { isBusy = false }
        clearFeedback()
        do {
            try await manager.confirmSync(entry, onChange: watchNotification)
        } catch {
            self.error = error.localizedDescription
        }
        await refreshWatchStatus()
    }

    private var watchNotification: @Sendable () -> Void {
        { [weak self] in
            Task { @MainActor [weak self] in
                await self?.refreshWatchStatus()
            }
        }
    }

    private func refreshWatchStatus() async {
        foldersRequiringSync = await manager.foldersRequiringSync()
    }

    func clearError() {
        error = nil
    }

    func clearFeedback() {
        clearError()
        status = nil
    }
}
