import SwiftUI
import WhyBlurryCore

struct MenuView: View {
    @ObservedObject var store: Store

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if store.displays.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "display").font(.largeTitle).foregroundStyle(.secondary)
                    Text("No external monitor").font(.headline)
                    Text("Plug one in and it shows up here.").foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
            }
            ForEach(store.displays) { DisplayCard(display: $0, store: store) }
            if let problem = store.problem {
                Label(problem, systemImage: "exclamationmark.triangle").font(.callout).foregroundStyle(.secondary)
            }
            Divider()
            Toggle("Keep it sharp after sleep", isOn: $store.keepsSharp)
                .help("Puts the color signal back when macOS changes it. Waits while a game is running or an app is full screen.")
            Toggle("Open at login", isOn: Binding(get: { store.opensAtLogin }, set: { store.opensAtLogin = $0 }))
            HStack {
                Button("Copy report") { store.copyReport() }
                Spacer()
                Button("Quit") { NSApplication.shared.terminate(nil) }.keyboardShortcut("q")
            }
        }
        .toggleStyle(.checkbox)
        .padding(14)
        .frame(width: 360)
    }
}

struct DisplayCard: View {
    let display: Display
    let store: Store

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(display.name).font(.headline)
                Spacer()
                Label(display.verdict, systemImage: display.isSharp ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                    .font(.callout.weight(.medium))
                    .foregroundStyle(display.isSharp ? Color.green : Color.orange)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(display.mode.summary)
                if let link = display.link { Text(link.summary) }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            ForEach(diagnose(display)) { FindingRow(finding: $0, display: display, store: store) }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 10))
    }
}

struct FindingRow: View {
    let finding: Finding
    let display: Display
    @ObservedObject var store: Store

    private var icon: (name: String, color: Color) {
        switch finding.severity {
        case .blurry: ("exclamationmark.triangle.fill", .orange)
        case .tip: ("lightbulb.fill", .yellow)
        case .info: ("info.circle", .secondary)
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: icon.name).foregroundStyle(icon.color).frame(width: 16)
            VStack(alignment: .leading, spacing: 2) {
                Text(finding.title).font(.callout.weight(.medium))
                Text(finding.detail).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                if let fix = finding.fix {
                    Button(fix.label) { Task { await store.apply(fix, to: display) } }
                        .controlSize(.small)
                        .disabled(store.isBusy)
                        .padding(.top, 4)
                }
            }
        }
    }
}
