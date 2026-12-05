import Foundation
import SwiftUI

extension Font {
    static let defaultPointSize: CGFloat = 15
    static let defaultFont = Font.system(size: defaultPointSize)
    static let defaultFontBold = Font.system(size: defaultPointSize, weight: .bold)
}

extension Color {
    static let appBlue = Color(red: 30.0 / 255, green: 104.0 / 255, blue: 206.0 / 255)
}

struct AppButtonStyle: ButtonStyle {
    static let minimumIconSize: CGFloat = 30

    @Environment(\.isEnabled) private var isEnabled
    let isPrimary: Bool
    var isIconOnly = false

    func makeBody(configuration: Configuration) -> some View {
        let minimumSize = isIconOnly ? Self.minimumIconSize : nil
        return configuration.label
            .font(.defaultFont)
            .foregroundStyle(isPrimary ? Color.white : Color.appBlue)
            .padding(.horizontal, isPrimary ? 12 : 0)
            .padding(.vertical, isPrimary ? 6 : 0)
            .frame(minWidth: minimumSize, minHeight: minimumSize)
            .background(isPrimary ? Color.appBlue : Color.clear, in: RoundedRectangle(cornerRadius: 5))
            .contentShape(Rectangle())
            .opacity(isEnabled ? (configuration.isPressed ? 0.75 : 1) : 0.5)
    }
}

extension ButtonStyle where Self == AppButtonStyle {
    static var appPrimary: AppButtonStyle { AppButtonStyle(isPrimary: true) }
    static var appTransparent: AppButtonStyle { AppButtonStyle(isPrimary: false) }
    static var appIcon: AppButtonStyle { AppButtonStyle(isPrimary: false, isIconOnly: true) }
}

enum ViewUtils {
    static func formattedSize(_ bytes: Int64) -> String {
        let kb = Double(bytes) / 1024
        let mb = kb / 1024
        let gb = mb / 1024
        if gb >= 1 { return String(format: "%.1f GB", gb) }
        if mb >= 1 { return String(format: "%.1f MB", mb) }
        return String(format: "%.0f KB", kb)
    }

    static func formattedFolderSummary(fileCount: Int, sizeBytes: Int64) -> String {
        let filesLabel = fileCount == 1 ? "file" : "files"
        return "\(fileCount.formatted()) \(filesLabel) | \(formattedSize(sizeBytes))"
    }
}
