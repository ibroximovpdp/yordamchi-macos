import AppKit
import SwiftUI

@main
struct YordamchiApp: App {
    var body: some Scene {
        WindowGroup {
            AssistantView()
                .frame(minWidth: 500, idealWidth: 560, minHeight: 600, idealHeight: 700)
        }
        .windowStyle(.hiddenTitleBar)
    }
}
