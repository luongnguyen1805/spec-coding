import SwiftUI
import UniformTypeIdentifiers

extension FolderManagerView {
    struct FirstPanelView: View {
        @ObservedObject var viewModel: ManageFoldersViewModel
        let onBack: () -> Void
        @State private var isChoosingFolder = false
        @State private var rootToRemove: FolderItem?

        private var isConfirmingRemoval: Binding<Bool> {
            Binding(
                get: { rootToRemove != nil },
                set: { if !$0 { rootToRemove = nil } }
            )
        }

        var body: some View {
            VStack(spacing: 0) {
                PanelTopBar(
                    onBack: onBack,
                    isScanning: viewModel.isScanning,
                    onRefresh: { viewModel.startScan() },
                    refreshHelp: "Re-scan folders"
                )
                Divider().padding(.vertical, 8)
                List {
                    Section("Root") {
                        ForEach(viewModel.topFolders) { folder in
                            HStack {
                                RootRowView(viewModel: viewModel, rootID: folder.id)
                                    .contentShape(Rectangle())
                                    .onTapGesture {
                                        viewModel.selectRoot(folder.id)
                                    }
                                if folder.path != "/" {
                                    Button {
                                        rootToRemove = folder
                                    } label: {
                                        Image(systemName: "trash")
                                            .foregroundStyle(.red)
                                    }
                                    .buttonStyle(.appIcon)
                                    .help("Remove Root Folder")
                                    .accessibilityLabel(Text("Remove Root Folder at \(folder.path)"))
                                }
                            }
                            .listRowBackground(
                                viewModel.selectedRootPath == folder.id
                                    ? Color.gray.opacity(0.15)
                                    : Color.clear
                            )
                        }
                    }
                }
                .listStyle(.sidebar)
                .accessibilityIdentifier("folders.drives")
                Divider()
                Button {
                    isChoosingFolder = true
                } label: {
                    Image(systemName: "plus")
                }
                .buttonStyle(.appIcon)
                .help("Add Root Folder")
                .accessibilityLabel("Add Root Folder")
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(8)
            }
            .fileImporter(isPresented: $isChoosingFolder, allowedContentTypes: [.folder]) { result in
                if case .success(let url) = result {
                    viewModel.addRoot(url)
                }
            }
            .alert("Remove Root Folder?", isPresented: isConfirmingRemoval, presenting: rootToRemove) { folder in
                Button("Remove", role: .destructive) {
                    viewModel.removeRoot(folder.id)
                }
                Button("Cancel", role: .cancel) {}
            } message: { folder in
                Text("Remove \(folder.path) from Manage Folders? The folder will stay on disk.")
            }
        }
    }
}

private struct RootRowView: View {
    @ObservedObject var viewModel: ManageFoldersViewModel
    let rootID: FolderItem.ID

    var body: some View {
        if let folder = viewModel.topFolders.first(where: { $0.id == rootID }) {
            HStack {
                Image(systemName: folder.path == "/" ? "internaldrive" : "folder")
                    .foregroundStyle(.secondary)
                Text(folder.name)
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .font(.defaultFont)
                Spacer()
                Text(ViewUtils.formattedSize(folder.sizeBytes))
                    .font(.defaultFont.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .padding(.all, 5)
            .frame(maxWidth: .infinity, alignment: .leading)
            .help(folder.path)
        }
    }
}
