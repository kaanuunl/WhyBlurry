import AppKit
import SwiftUI
import WhyBlurryCore

struct WhyBlurryApp: App {
    @StateObject private var store = Store()

    var body: some Scene {
        MenuBarExtra {
            MenuView(store: store).onAppear { store.refresh() }
        } label: {
            Image(systemName: store.isSharp ? "display" : "display.trianglebadge.exclamationmark")
                .accessibilityLabel(store.isSharp ? "Monitors are sharp" : "A monitor could be sharper")
        }
        .menuBarExtraStyle(.window)
    }
}

let arguments = CommandLine.arguments
if arguments.contains("--report") {
    print(report(Monitors.external(), system: System.summary))
} else if let index = arguments.firstIndex(of: "--render"), arguments.indices.contains(index + 1) {
    MainActor.assumeIsolated { Demo.render(to: URL(fileURLWithPath: arguments[index + 1])) }
} else {
    WhyBlurryApp.main()
}
