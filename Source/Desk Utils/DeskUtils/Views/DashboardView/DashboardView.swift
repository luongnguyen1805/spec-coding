import SwiftUI

struct DashboardView: View {
    @Binding var showSoftwareManager: Bool
    @Binding var showFolderManager: Bool
    @Binding var showFolderSync: Bool
    @Binding var showFolderFill: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 16),
                                GridItem(.flexible(), spacing: 16),
                                GridItem(.flexible(), spacing: 16)]
                      , spacing: 16) {
                DashboardCard(
                    title: "Manage Applications and Packages",
                    icon: "shippingbox.fill",
                    color: .blue
                ) {
                    showSoftwareManager = true
                }
                .accessibilityIdentifier("dashboard.software")
                DashboardCard(
                    title: "Manage Folders",
                    icon: "internaldrive.fill",
                    color: .orange
                ) {
                    showFolderManager = true
                }
                .accessibilityIdentifier("dashboard.folders")
                DashboardCard(
                    title: "Folder Sync",
                    icon: "arrow.left.arrow.right",
                    color: .green
                ) {
                    showFolderSync = true
                }
                .accessibilityIdentifier("dashboard.folderSync")
                DashboardCard(
                    title: "Folder Fill",
                    icon: "tray.and.arrow.down.fill",
                    color: .purple
                ) {
                    showFolderFill = true
                }
                .accessibilityIdentifier("dashboard.folderFill")
            }
            .padding(24)

            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}
