import Foundation

actor FolderManager {
    private let tracker = FolderTracker()
    private var latestRequest = 0

    func startScanning(
        root: FolderItem,
        request: Int,
        useCompletedSnapshot: Bool,
        onReport: @escaping @Sendable (FolderItem) -> Void,
        onComplete: @escaping @Sendable (FolderItem) -> Void
    ) {
        guard request > latestRequest else { return }
        latestRequest = request
        tracker.scan(
            root: root,
            request: request,
            useCompletedSnapshot: useCompletedSnapshot,
            onReport: onReport,
            onComplete: onComplete
        )
    }

    func stopScanning(request: Int) {
        guard request > latestRequest else { return }
        latestRequest = request
        tracker.stop()
    }
}
