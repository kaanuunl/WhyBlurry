import AppKit
import Combine
import SwiftUI

/// Asks whether the new picture is fine. No answer means no, because the monitor may be black.
@MainActor
enum ConfirmPanel {
    static let seconds = 15

    static func ask(about name: String) async -> Bool {
        let panel = NSPanel(contentRect: .zero, styleMask: [.titled, .nonactivatingPanel, .fullSizeContentView],
                            backing: .buffered, defer: false)
        panel.titlebarAppearsTransparent = true
        panel.level = .modalPanel
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        let answer: Bool = await withCheckedContinuation { continuation in
            var isAnswered = false
            panel.contentView = NSHostingView(rootView: ConfirmView(name: name) { keep in
                guard !isAnswered else { return }
                isAnswered = true
                continuation.resume(returning: keep)
            })
            panel.setContentSize(panel.contentView!.fittingSize)
            panel.center()
            panel.makeKeyAndOrderFront(nil)
        }
        panel.close()
        return answer
    }
}

struct ConfirmView: View {
    let name: String
    let answer: (Bool) -> Void
    @State private var left = ConfirmPanel.seconds
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: 14) {
            Text("Does \(name) look good?").font(.headline)
            Text("Going back in \(left) seconds.").foregroundStyle(.secondary).monospacedDigit()
            HStack {
                Button("Go back") { answer(false) }.keyboardShortcut(.cancelAction)
                Button("Keep it") { answer(true) }.keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 320)
        .onReceive(timer) { _ in
            left -= 1
            if left <= 0 { answer(false) }
        }
    }
}
