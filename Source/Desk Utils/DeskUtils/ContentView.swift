import SwiftUI

struct ContentView: View {
    @State private var showSoftwareManager = false
    @State private var showFolderManager = false
    @State private var showFolderSync = false
    @State private var showFolderFill = false
    @StateObject private var softwareViewModel = SoftwareViewModel()
    @StateObject private var foldersViewModel = ManageFoldersViewModel()
    @StateObject private var folderSyncViewModel = FolderSyncViewModel()
    @StateObject private var folderFillViewModel = FolderFillViewModel()

    var body: some View {
        if showSoftwareManager {
            SoftwareManagerView(viewModel: softwareViewModel) {
                showSoftwareManager = false
            }
        } else if showFolderManager {
            FolderManagerView(viewModel: foldersViewModel) {
                showFolderManager = false
            }
        } else if showFolderSync {
            FolderSyncView(viewModel: folderSyncViewModel) {
                showFolderSync = false
            }
        } else if showFolderFill {
            FolderFillView(viewModel: folderFillViewModel) {
                showFolderFill = false
            }
        } else {
            DashboardView(
                showSoftwareManager: $showSoftwareManager,
                showFolderManager: $showFolderManager,
                showFolderSync: $showFolderSync,
                showFolderFill: $showFolderFill
            )
        }
    }
}
