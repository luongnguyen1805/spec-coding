import SwiftUI
import UniformTypeIdentifiers

extension FolderManagerView {
    struct FirstPanelView: View {
        @ObservedObject var viewModel: ManageFoldersViewModel
        let onBack: () -> Void
        @State private var isChoosingFolder = false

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
                        ForEach(viewModel.topFolders, id: \.sizeRefreshID) { folder in
                            RootRowView(folder: folder)
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    viewModel.selectRoot(folder.path)
                                }
                                .listRowBackground(
                                    viewModel.selectedRootPath == folder.path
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
            .navigationTitle("Folder Manager")
        }
    }
}

private struct RootRowView: View {
    let folder: FolderItem

    var body: some View {
        HStack {
            Image(systemName: folder.path == "/" ? "internaldrive" : "folder")
                .foregroundStyle(.secondary)
            Text(folder.name)
                .foregroundStyle(.primary)
                .lineLimit(1)
                .font(.defaultFont)
            Spacer()
            Text(ViewUtils.formattedFolderSummary(fileCount: folder.fileCount, sizeBytes: folder.sizeBytes))
                .font(.defaultFont.monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .padding(.all, 5)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
