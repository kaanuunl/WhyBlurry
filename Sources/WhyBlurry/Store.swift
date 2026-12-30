import AppKit
import ServiceManagement
import WhyBlurryCore

@MainActor
final class Store: ObservableObject {
    @Published private(set) var displays: [Display] = []
    @Published private(set) var isBusy = false
    @Published private(set) var problem: String?
    @Published var keepsSharp: Bool {
        didSet {
            UserDefaults.standard.set(keepsSharp, forKey: "keepsSharp")
            if keepsSharp { check() }
        }
    }

    private var keeper: KeepSharp
    private var checkTask: Task<Void, Never>?
    /// A correction is waiting for a game or a full screen app to go away.
    private var isPostponed = false

    var isSharp: Bool { displays.allSatisfy(\.isSharp) }

    init(displays: [Display]? = nil) {
        let chosen = UserDefaults.standard.data(forKey: "chosen").flatMap { try? JSONDecoder().decode([String: Link].self, from: $0) }
        keeper = KeepSharp(chosen: chosen ?? [:])
        keepsSharp = UserDefaults.standard.bool(forKey: "keepsSharp")
        if let displays {
            self.displays = displays
        } else {
            watch()
            check()
        }
    }

    func refresh() { displays = Monitors.external() }

    // MARK: Fixing

    func apply(_ fix: Fix, to display: Display) async {
        guard !isBusy else { return }
        isBusy = true
        problem = nil
        defer { isBusy = false }

        let worked = await Monitors.apply(modeID: fix.modeID, link: fix.link, to: display.id)
        let looksTheSame = fix.modeID == nil && fix.link == display.link
        var keep = worked
        if worked, !looksTheSame { keep = await ConfirmPanel.ask(about: display.name) }
        if keep {
            if let link = fix.link {
                keeper.chosen[display.uuid] = link
                UserDefaults.standard.set(try? JSONEncoder().encode(keeper.chosen), forKey: "chosen")
            }
        } else {
            _ = await Monitors.apply(modeID: display.mode.id, link: display.link, to: display.id)
            if !worked { problem = "macOS did not switch \(display.name). It is back the way it was." }
        }
        refresh()
    }

    // MARK: Watching

    private func watch() {
        CGDisplayRegisterReconfigurationCallback({ _, flags, store in
            guard !flags.contains(.beginConfigurationFlag), let store else { return }
            let owner = Unmanaged<Store>.fromOpaque(store).takeUnretainedValue()
            Task { @MainActor in owner.check() }
        }, Unmanaged.passUnretained(self).toOpaque())

        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification] {
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in self?.check() }
            }
        }
        for name in [NSWorkspace.didActivateApplicationNotification, NSWorkspace.didTerminateApplicationNotification,
                     NSWorkspace.activeSpaceDidChangeNotification] {
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in if self?.isPostponed == true { self?.check() } }
            }
        }
    }

    /// Looks again once the monitors have settled. macOS often changes the signal a moment after waking them.
    private func check() {
        checkTask?.cancel()
        checkTask = Task {
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled, !isBusy else { return }
            refresh()
            guard keepsSharp else { return }
            isPostponed = Busy.isNow
            guard !isPostponed else { return }
            isBusy = true
            defer { isBusy = false }
            for display in displays {
                guard let link = keeper.correction(for: display) else { continue }
                _ = await Monitors.apply(modeID: nil, link: link, to: display.id)
            }
            refresh()
        }
    }

    // MARK: Other

    var opensAtLogin: Bool {
        get { SMAppService.mainApp.status == .enabled }
        set {
            objectWillChange.send()
            do {
                if newValue { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            } catch {
                problem = "macOS did not change the login item. Move WhyBlurry to Applications and try again."
            }
        }
    }

    func copyReport() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(report(displays, system: System.summary), forType: .string)
    }
}

enum System {
    static var summary: String {
        var size = 0
        sysctlbyname("hw.model", nil, &size, nil, 0)
        var model = [CChar](repeating: 0, count: max(size, 1))
        sysctlbyname("hw.model", &model, &size, nil, 0)
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
        return "WhyBlurry \(version) · macOS \(ProcessInfo.processInfo.operatingSystemVersionString) · \(String(cString: model))"
    }
}
