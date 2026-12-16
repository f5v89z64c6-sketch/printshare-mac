import AppKit
import PDFKit
import ServiceManagement

/// PrintShare app.
///
/// - Started by the share extension through printshare://print?file=…, it shows
///   the standard macOS print dialog for the PDF. A Dock icon is shown only while
///   a print dialog is open, so it can be found again behind other windows.
/// - Opened by hand (Finder, Launchpad), it shows a short "how to use" window.
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var receivedURL = false
    private var pending: [PDFDocument] = []
    private var printing = false
    private var settingsWindow: NSWindow?

    // MARK: - Launch

    func applicationWillFinishLaunching(_ notification: Notification) {
        buildMainMenu()
        NSAppleEventManager.shared().setEventHandler(
            self, andSelector: #selector(handleURL(_:reply:)),
            forEventClass: AEEventClass(kInternetEventClass), andEventID: AEEventID(kAEGetURL))
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        HandOff.removeLeftovers()
        let event = NSAppleEventManager.shared().currentAppleEvent
        let openedByUser = event?.eventID == AEEventID(kAEOpenApplication)
        let launchedAtLogin = event?.paramDescriptor(forKeyword: AEKeyword(keyAEPropData))?
            .enumCodeValue == OSType(keyAELaunchedAsLogInItem)

        // An earlier test version could register PrintShare as a login item:
        // remove it if it is still there.
        if SMAppService.mainApp.status != .notRegistered {
            try? SMAppService.mainApp.unregister()
        }
        if launchedAtLogin {
            NSApp.terminate(nil)
            return
        }

        if openedByUser {
            showSettings()
        } else if event == nil {
            // Unknown launch: show the settings unless a print request arrives.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [self] in
                if !receivedURL { showSettings() }
            }
        }
    }

    /// Opened again from the Finder or Launchpad while already running.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !printing { showSettings() }
        return false
    }

    // MARK: - Printing

    @objc private func handleURL(_ event: NSAppleEventDescriptor, reply: NSAppleEventDescriptor) {
        receivedURL = true
        guard let string = event.paramDescriptor(forKeyword: keyDirectObject)?.stringValue,
              let components = URLComponents(string: string),
              components.scheme == HandOff.urlScheme,
              let name = components.queryItems?.first(where: { $0.name == "file" })?.value,
              let path = HandOff.path(forFileName: name),
              let data = HandOff.takeFile(at: path),
              let document = PDFDocument(data: data) else {
            if !printing { finishWork() }
            return
        }
        pending.append(document)
        if printing {
            // A print dialog is already open (maybe hidden behind other windows):
            // bring it back; this document will be printed right after it.
            NSApp.activate(ignoringOtherApps: true)
        } else {
            whenActive { self.printPending() }
        }
    }

    /// Prints the queued documents one after the other.
    private func printPending() {
        printing = true
        let observer = NotificationCenter.default.addObserver(
            forName: NSWindow.didBecomeKeyNotification, object: nil, queue: nil) { [weak self] note in
            guard let window = note.object as? NSWindow, window !== self?.settingsWindow else { return }
            // Behave like an ordinary window: go behind other apps' windows when
            // you switch to them, instead of floating above everything.
            window.level = .normal
            window.hidesOnDeactivate = false
            // Dock icon (and ⌘Tab entry) while the dialog is open, to get back to it.
            if NSApp.activationPolicy() != .regular { NSApp.setActivationPolicy(.regular) }
        }
        while !pending.isEmpty {
            let document = pending.removeFirst()
            let printInfo = (NSPrintInfo.shared.copy() as? NSPrintInfo) ?? NSPrintInfo()
            if let operation = document.printOperation(for: printInfo,
                                                       scalingMode: .pageScaleToFit,
                                                       autoRotate: true) {
                operation.showsPrintPanel = true
                operation.showsProgressPanel = true
                operation.run()   // standard print dialog; returns after Print or Cancel
            }
        }
        NotificationCenter.default.removeObserver(observer)
        printing = false
        HandOff.removeLeftovers()
        finishWork()
    }

    /// Called when there is nothing left to show: hides the Dock icon at once,
    /// gives the focus back, then quits.
    private func finishWork() {
        if let settingsWindow, settingsWindow.isVisible { return }
        NSApp.hide(nil)
        NSApp.setActivationPolicy(.accessory)
        NSApp.terminate(nil)
    }

    /// Runs `action` once the app is active (at most 0.15 s later), so that the
    /// print dialog does not appear inactive and then switch to active, without
    /// delaying it noticeably when macOS is slow to hand over the focus.
    private func whenActive(_ action: @escaping () -> Void) {
        if NSApp.isActive { action(); return }
        var done = false
        var observer: NSObjectProtocol?
        let run = {
            guard !done else { return }
            done = true
            if let observer { NotificationCenter.default.removeObserver(observer) }
            action()
        }
        observer = NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { _ in run() }
        NSApp.activate(ignoringOtherApps: true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { run() }
    }

    // MARK: - "How to use" window

    private func showSettings() {
        if settingsWindow == nil { buildSettingsWindow() }
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.center()
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    private func buildSettingsWindow() {
        let width: CGFloat = 440

        func wrapping(_ text: String, size: CGFloat = NSFont.systemFontSize,
                      color: NSColor = .labelColor) -> NSTextField {
            let label = NSTextField(wrappingLabelWithString: text)
            label.font = .systemFont(ofSize: size)
            label.textColor = color
            label.preferredMaxLayoutWidth = width
            label.widthAnchor.constraint(equalToConstant: width).isActive = true
            return label
        }

        let title = NSTextField(labelWithString: "PrintShare")
        title.font = .boldSystemFont(ofSize: 15)

        let intro = wrapping(L(
            "Ajoute « Imprimer » au menu Partager des PDF. S'il n'apparaît pas : Partager → Modifier les extensions… → cochez « Imprimer ».",
            "Adds “Print” to the Share menu of PDFs. If it is missing: Share → Edit Extensions… → turn on “Print”."))

        let ok = NSButton(title: "OK", target: self, action: #selector(closeSettings))
        ok.keyEquivalent = "\r"
        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let buttons = NSStackView(views: [spacer, ok])
        buttons.widthAnchor.constraint(equalToConstant: width).isActive = true

        let stack = NSStackView(views: [title, intro, buttons])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 12
        stack.edgeInsets = NSEdgeInsets(top: 20, left: 20, bottom: 20, right: 20)

        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: width + 40, height: 200),
                              styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.title = "PrintShare"
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.contentView = stack
        window.setContentSize(stack.fittingSize)
        settingsWindow = window
    }

    @objc private func closeSettings() {
        settingsWindow?.close()
    }

    func windowWillClose(_ notification: Notification) {
        guard (notification.object as? NSWindow) === settingsWindow else { return }
        DispatchQueue.main.async { [self] in
            if !printing { finishWork() }
        }
    }

    // MARK: - Menu

    private func buildMainMenu() {
        let mainMenu = NSMenu()
        let appItem = NSMenuItem()
        mainMenu.addItem(appItem)
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: L("Quitter PrintShare", "Quit PrintShare"),
                        action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        NSApp.mainMenu = mainMenu
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)  // no Dock icon unless a window is shown
app.run()
