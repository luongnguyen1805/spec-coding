import SwiftUI

struct DashboardCard: View {
    let title: String
    let icon: String
    let color: Color
    let action: () -> Void

    private let tileHeight: CGFloat = 64

    var body: some View {
        Button(action: action) {
            HStack(spacing: 16) {
                Image(systemName: icon)
                    .resizable()
                    .scaledToFit()
                    .frame(height: tileHeight)
                    .fixedSize(horizontal: true, vertical: false)
                    .foregroundStyle(color)
                    .accessibilityHidden(true)

                Text(title)
                    .multilineTextAlignment(.leading)
                    .lineLimit(3, reservesSpace: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.appTransparent)
    }
}
