import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let model: AppModel
    /// The made-up Mac the self-test runs on, in place of the real one.
    private let demo: Demo?
    private var panel: PanelController?
    private var statusItem: StatusItemController?
    private var terminationSignal: (any DispatchSourceSignal)?
    private var hasRepliedToTerminate = false

    init(demo: Demo? = nil) {
        self.demo = demo
        model = demo?.model ?? AppModel()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Two copies would both set the brightness and each draw a capsule.
        // The self-test's made-up Mac changes nothing, so it may run beside the real app.
        if demo == nil, let bundleID = Bundle.main.bundleIdentifier,
           NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).contains(where: { $0 != .current }) {
            hasRepliedToTerminate = true
            exit(0)
        }
        let panel = PanelController(model: model)
        let statusItem = StatusItemController(model: model, panel: panel)
        self.statusItem = statusItem
        self.panel = panel
        terminateOnSIGTERM()
        model.start()
        if let demo, let button = statusItem.button {
            SelfTest.run(demo: demo, panel: panel, button: button)
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        statusItem?.showPanel()
        return false
    }

    /// Restores keyboard auto-brightness before quitting, but never holds up
    /// logout for more than two seconds: if the private framework hangs, the
    /// recovery marker stays behind and the next launch finishes the job.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        panel?.close()
        Task {
            await model.shutdown()
            replyToTerminate(sender)
        }
        Task {
            try? await Task.sleep(for: .seconds(2))
            replyToTerminate(sender)
        }
        return .terminateLater
    }

    private func replyToTerminate(_ sender: NSApplication) {
        guard !hasRepliedToTerminate else { return }
        hasRepliedToTerminate = true
        sender.reply(toApplicationShouldTerminate: true)
    }

    /// `kill`, `make install` and some logout paths send SIGTERM; route it
    /// through the normal quit so keyboard auto-brightness is restored.
    private func terminateOnSIGTERM() {
        signal(SIGTERM, SIG_IGN)
        let source = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
        source.setEventHandler {
            MainActor.assumeIsolated { NSApp.terminate(nil) }
        }
        source.resume()
        terminationSignal = source
    }
}
