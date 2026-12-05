import SwiftUI

struct FolderManagerView: View {
    @ObservedObject var viewModel: ManageFoldersViewModel
    let onBack: () -> Void

    var body: some View {
        NavigationSplitView {
            FirstPanelView(viewModel: viewModel, onBack: onBack)
                .navigationSplitViewColumnWidth(min: 300, ideal: 300, max: 500)
        } content: {
            SecondPanelView(viewModel: viewModel)
                .navigationTitle("")
                .navigationSplitViewColumnWidth(min: 350, ideal: 350, max: 500)
        } detail: {
            DetailPanelView(viewModel: viewModel)
                .navigationTitle("")
                .navigationSplitViewColumnWidth(min: 400, ideal: 400)
        }
        .onAppear { viewModel.handleAppear() }
        .onDisappear { viewModel.stopScan() }
    }
}
