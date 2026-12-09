import SwiftUI

@main
struct DeskUtilsApp: App {
    private var windowTitle: String {
        let bundle = Bundle.main
        let appName = bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String ?? "Desktop Utilities"
        guard let version = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
              !version.isEmpty else {
            return appName
        }
        return "\(appName) (\(version))"
    }

    var body: some Scene {
        WindowGroup(Text(verbatim: windowTitle)) {
            ContentView(baseWindowTitle: windowTitle)
                .font(.defaultFont)
                .tint(.appBlue)
                .frame(minWidth: 1200, minHeight: 600)
        }
        .windowStyle(.titleBar)
        .windowToolbarStyle(.unified(showsTitle: true))
        .defaultSize(width: 1200, height: 600)
        .commands {
            CommandGroup(replacing: .newItem) {}
        }
    }
}
