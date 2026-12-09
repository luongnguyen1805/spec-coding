import AppKit
import SwiftUI

struct FolderFillView: View {
    @ObservedObject var viewModel: FolderFillViewModel
    let onBack: () -> Void

    @State private var selectedID: FolderFill.ID?
    @State private var showsAddForm = false
    @State private var destination: URL?
    @State private var versionSource = ""
    @State private var archiveSource = ""
    @State private var sourceEdit: SourceEdit?
    @State private var sourceDraft = ""
    @State private var syncConfirmation: FolderFill?
    @State private var entryToRemove: FolderFill?

    private struct SourceEdit: Identifiable {
        let id: FolderFill.ID
        let source: FolderFill.Source

        var title: String {
            source == .version ? "Version Source" : "Archive Source"
        }
    }

    private var selectedFill: FolderFill? {
        viewModel.fills.first { $0.id == selectedID }
    }

    var body: some View {
        NavigationSplitView {
            sidebar
                .navigationSplitViewColumnWidth(min: 300, ideal: 300, max: 500)
        } detail: {
            detail
                .navigationSplitViewColumnWidth(min: 400, ideal: 560)
        }
        .font(.defaultFont)
        .task { await viewModel.load() }
        .sheet(isPresented: $showsAddForm) { addForm }
        .sheet(item: $sourceEdit, onDismiss: { viewModel.clearError() }) { editSourceForm($0) }
        .alert("Confirm Folder Sync", isPresented: Binding(
            get: { syncConfirmation != nil },
            set: { if !$0 { syncConfirmation = nil } }
        ), presenting: syncConfirmation) { entry in
            Button("Confirm Sync") {
                Task { await viewModel.confirmSync(id: entry.id) }
            }
            Button("Cancel", role: .cancel) {}
        } message: { entry in
            Text("Confirm that you’ve synced changes in \(entry.folder.lastPathComponent).")
        }
        .alert("Remove Folder?", isPresented: Binding(
            get: { entryToRemove != nil },
            set: { if !$0 { entryToRemove = nil } }
        ), presenting: entryToRemove) { entry in
            Button("Remove", role: .destructive) {
                Task {
                    if await viewModel.remove(id: entry.id), selectedID == entry.id {
                        selectedID = nil
                    }
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: { entry in
            Text("Remove \(entry.folder.path) from Folder Fill? The folder will stay on disk.")
        }
    }

    private var sidebar: some View {
        VStack(spacing: 0) {
            Button(action: onBack) {
                Label("Dashboard", systemImage: "arrow.left")
            }
            .buttonStyle(.appTransparent)
            .accessibilityIdentifier("navigation.dashboard")
            .disabled(viewModel.isBusy)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)

            Divider().padding(.vertical, 8)
            List {
                Section("Folders") {
                    ForEach(viewModel.fills) { entry in
                        HStack {
                            Button {
                                if selectedID != entry.id {
                                    viewModel.clearFeedback()
                                }
                                selectedID = entry.id
                            } label: {
                                Label(entry.folder.lastPathComponent, systemImage: "folder")
                                    .lineLimit(1)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.appTransparent)
                            .help(entry.folder.path)

                            Button {
                                entryToRemove = entry
                            } label: {
                                Image(systemName: "trash")
                                    .foregroundStyle(.red)
                            }
                            .buttonStyle(.appIcon)
                            .help("Remove Folder")
                            .accessibilityLabel(Text("Remove Folder at \(entry.folder.path)"))
                        }
                        .listRowBackground(selectedID == entry.id ? Color.gray.opacity(0.15) : Color.clear)
                        .disabled(viewModel.isBusy)
                    }
                }
            }
            .listStyle(.sidebar)

            Divider()
            Button {
                destination = nil
                versionSource = ""
                archiveSource = ""
                viewModel.clearError()
                showsAddForm = true
            } label: {
                Label("Add Folder", systemImage: "plus")
            }
            .buttonStyle(.appTransparent)
            .disabled(viewModel.isBusy)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(8)
        }
    }

    private var detail: some View {
        Group {
            if let selectedFill {
                VStack(alignment: .leading, spacing: 12) {
                    CardContainer(title: selectedFill.folder.lastPathComponent) {
                        Text(selectedFill.folder.path)
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)

                        sourceRow(.version, url: selectedFill.versionSource, id: selectedFill.id)
                        sourceRow(.archive, url: selectedFill.archiveSource, id: selectedFill.id)

                        fillActions(for: selectedFill)

                        if viewModel.isBusy || viewModel.status != nil || viewModel.error != nil {
                            updateStatus
                        }
                    }
                }
                .padding(20)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            } else if viewModel.isBusy || viewModel.error != nil {
                updateStatus
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ContentUnavailableView(
                    viewModel.fills.isEmpty ? "No Folders" : "Select a Folder",
                    systemImage: "folder"
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    private func fillActions(for entry: FolderFill) -> some View {
        let requiresSync = viewModel.foldersRequiringSync.contains(entry.id)
        return HStack(spacing: 8) {
            Spacer(minLength: 0)
            if requiresSync {
                Label("Sync this folder before filling.", systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.orange)
                Button("Synced…") { syncConfirmation = entry }
                    .buttonStyle(.appTransparent)
                    .disabled(viewModel.isBusy)
            }
            Button("Fill") {
                Task { await viewModel.fill(id: entry.id) }
            }
            .buttonStyle(.appPrimary)
            .disabled(viewModel.isBusy || requiresSync)
        }
    }

    private func sourceRow(_ source: FolderFill.Source, url: URL, id: FolderFill.ID) -> some View {
        let edit = SourceEdit(id: id, source: source)
        return HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(edit.title)
                    .foregroundStyle(.secondary)
                Text(url.isFileURL ? url.path : url.absoluteString)
                    .textSelection(.enabled)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Button {
                viewModel.clearError()
                sourceDraft = url.isFileURL ? url.path : url.absoluteString
                sourceEdit = edit
            } label: {
                Image(systemName: "pencil")
            }
            .buttonStyle(.appIcon)
            .accessibilityLabel("Edit \(edit.title)")
            .help("Edit \(edit.title)")
            .disabled(viewModel.isBusy)
        }
    }

    private func editSourceForm(_ edit: SourceEdit) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Edit \(edit.title)")
                .font(.defaultFontBold)
            sourceField(edit.title, text: $sourceDraft)

            if let error = viewModel.error {
                Label(error, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.red)
            }

            HStack {
                Spacer()
                Button("Cancel") { sourceEdit = nil }
                    .buttonStyle(.appTransparent)
                    .keyboardShortcut(.cancelAction)
                Button("Save") {
                    Task {
                        if await viewModel.updateSource(id: edit.id, source: edit.source, value: sourceDraft) {
                            sourceEdit = nil
                        }
                    }
                }
                .buttonStyle(.appPrimary)
                .keyboardShortcut(.defaultAction)
                .disabled(sourceDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .font(.defaultFont)
        .padding(24)
        .frame(width: 560)
        .disabled(viewModel.isBusy)
        .interactiveDismissDisabled(viewModel.isBusy)
    }

    private var updateStatus: some View {
        HStack(spacing: 8) {
            if viewModel.isBusy {
                ProgressView()
                    .controlSize(.small)
            }
            if let error = viewModel.error {
                Label(error, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.red)
            } else if let status = viewModel.status {
                Text(status)
            }
        }
    }

    private var addForm: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Add Folder")
                .font(.defaultFontBold)

            HStack {
                Button("Choose Folder…") {
                    if let folder = chooseFile(directory: true) {
                        destination = folder
                    }
                }
                .buttonStyle(.appTransparent)
                if let destination {
                    Text(destination.path)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }

            sourceField("Version Source", text: $versionSource)
            sourceField("Archive Source", text: $archiveSource)

            Text("Use a local file or a public direct download link. A newer archive replaces the destination’s contents.")
                .foregroundStyle(.secondary)

            if let error = viewModel.error {
                Label(error, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.red)
            }

            HStack {
                Spacer()
                Button("Cancel") {
                    viewModel.clearError()
                    showsAddForm = false
                }
                .buttonStyle(.appTransparent)
                .keyboardShortcut(.cancelAction)

                Button("Add") {
                    guard let destination else { return }
                    Task {
                        if await viewModel.add(folder: destination, versionSource: versionSource, archiveSource: archiveSource) {
                            showsAddForm = false
                        }
                    }
                }
                .buttonStyle(.appPrimary)
                .keyboardShortcut(.defaultAction)
                .disabled(destination == nil || versionSource.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                          archiveSource.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .font(.defaultFont)
        .padding(24)
        .frame(width: 560)
        .disabled(viewModel.isBusy)
        .interactiveDismissDisabled(viewModel.isBusy)
    }

    private func sourceField(_ title: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
            HStack {
                TextField("Absolute file path or HTTPS URL", text: text)
                    .accessibilityLabel(title)
                Button("Choose File…") {
                    if let file = chooseFile(directory: false) {
                        text.wrappedValue = file.path
                    }
                }
                .buttonStyle(.appTransparent)
                .accessibilityLabel("Choose file for \(title)")
            }
        }
    }

    private func chooseFile(directory: Bool) -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = directory
        panel.canChooseFiles = !directory
        panel.allowsMultipleSelection = false
        return panel.runModal() == .OK ? panel.url : nil
    }
}
