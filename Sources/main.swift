import AppKit

let windowFlickVersion = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "2.4.1"

// Push. Keep the small menu bar mark still and let macOS supply the tint.
private func menuBarIcon() -> NSImage {
    let icon = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
        NSColor.black.setStroke()
        NSColor.black.setFill()
        let frame = NSBezierPath(roundedRect: NSRect(x: 7, y: 4.35, width: 10.4, height: 9.3),
                                 xRadius: 1.55, yRadius: 1.55)
        frame.lineWidth = 1.15
        frame.stroke()

        for x: CGFloat in [9.1, 11.2, 13.3] {
            NSBezierPath(ovalIn: NSRect(x: x - 0.7, y: 10.75, width: 1.4, height: 1.4)).fill()
        }

        let arrow = NSBezierPath()
        arrow.lineWidth = 1.2
        arrow.lineCapStyle = .round
        arrow.lineJoinStyle = .round
        arrow.move(to: NSPoint(x: 0.75, y: 9))
        arrow.line(to: NSPoint(x: 4.95, y: 9))
        arrow.move(to: NSPoint(x: 2.85, y: 11.1))
        arrow.line(to: NSPoint(x: 4.95, y: 9))
        arrow.line(to: NSPoint(x: 2.85, y: 6.9))
        arrow.stroke()
        return true
    }
    icon.isTemplate = true
    icon.accessibilityDescription = "Window Flick"
    return icon
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var settings = ShortcutSettings.load()
    private let hotkeys = HotKeys()
    private let engine = WindowEngine()
    private var preferences: PreferencesController!
    private var statusItem: NSStatusItem!
    private var lastApp: NSRunningApplication?
    private var appObserver: NSObjectProtocol?
    private var screenObserver: NSObjectProtocol?
    private var verification = 0
    private var busy = false
    private var activeTargetPID: Int32?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        // Supply a normal application menu for keyboard focus and Command-Q.
        let main = NSMenu()
        let root = NSMenuItem()
        main.addItem(root)
        let appMenu = NSMenu()
        root.submenu = appMenu
        appMenu.addItem(withTitle: "Quit Window Flick", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        NSApp.mainMenu = main
        rememberFrontApp()
        appObserver = NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] note in
            guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
                  app.processIdentifier != ProcessInfo.processInfo.processIdentifier else { return }
            if let self = self, self.busy, self.activeTargetPID != app.processIdentifier {
                self.verification += 1
                self.busy = false
            }
            self?.lastApp = app
            self?.preferences?.setTarget(app.localizedName)
        }
        screenObserver = NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            self?.engine.resetCycles()
            self?.verification += 1
            self?.busy = false
        }
        preferences = PreferencesController(settings: settings)
        preferences.update(settings)
        preferences.setTarget(lastApp?.localizedName)
        preferences.changeShortcut = { [weak self] behavior, shortcut in self?.changeShortcut(behavior, shortcut: shortcut) }
        preferences.tryBehavior = { [weak self] behavior in self?.perform(behavior) }
        preferences.resetShortcuts = { [weak self] in self?.replaceSettings(.defaults) }
        preferences.recordingChanged = { [weak self] recording in
            guard let self = self else { return }
            if recording { self.hotkeys.clear() } else { _ = self.hotkeys.install(self.settings) }
        }
        hotkeys.fire = { [weak self] behavior in self?.perform(behavior) }
        let failures = hotkeys.install(settings)
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = menuBarIcon()
        statusItem.button?.toolTip = "Window Flick"
        rebuildMenu()
        if !failures.isEmpty {
            preferences.setStatus(failures.joined(separator: "\n"), error: true)
            showPreferences()
        } else if !UserDefaults.standard.bool(forKey: "directionalWelcomeV1") {
            UserDefaults.standard.set(true, forKey: "directionalWelcomeV1")
            preferences.setStatus("Five directional shortcuts are ready. Review the new assignments, then select an app window.")
            showPreferences()
        }
    }
    private func rememberFrontApp() {
        if let app = NSWorkspace.shared.frontmostApplication,
           app.processIdentifier != ProcessInfo.processInfo.processIdentifier {
            lastApp = app
            preferences?.setTarget(app.localizedName)
        }
    }
    private func rebuildMenu() {
        let menu = NSMenu()
        for (index, behavior) in Behavior.allCases.enumerated() {
            let shortcut = settings.bindings[behavior.rawValue]?.label ?? "off"
            let item = menu.addItem(withTitle: "\(behavior.title)    \(shortcut)", action: #selector(menuBehavior(_:)), keyEquivalent: "")
            item.target = self; item.tag = index
        }
        menu.addItem(.separator())
        let preferences = menu.addItem(withTitle: "Settings…", action: #selector(showPreferences), keyEquivalent: "")
        preferences.target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit Window Flick", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "")
        statusItem.menu = menu
    }
    @objc private func menuBehavior(_ sender: NSMenuItem) {
        guard Behavior.allCases.indices.contains(sender.tag) else { return }
        perform(Behavior.allCases[sender.tag])
    }
    @objc private func showPreferences() {
        rememberFrontApp()
        preferences.refreshPermission()
        NSApp.activate(ignoringOtherApps: true)
        preferences.showWindow(nil)
        preferences.window?.makeKeyAndOrderFront(nil)
    }
    private func changeShortcut(_ behavior: Behavior, shortcut: Shortcut?) {
        var candidate = settings
        candidate.bindings[behavior.rawValue] = shortcut
        replaceSettings(candidate)
    }
    private func replaceSettings(_ candidate: ShortcutSettings) {
        var used: [Shortcut] = []
        for behavior in Behavior.allCases {
            guard let shortcut = candidate.bindings[behavior.rawValue] else { continue }
            guard !used.contains(shortcut) else {
                preferences.update(settings)
                preferences.setStatus("That shortcut is already assigned to another behavior. Choose a different combination.", error: true)
                return
            }
            used.append(shortcut)
        }
        // Save each edit even if another row still conflicts with another app.
        // This lets users resolve several conflicts one at a time.
        settings = candidate
        settings.save()
        let failures = hotkeys.install(settings)
        preferences.update(settings)
        preferences.setStatus(failures.isEmpty ? "Shortcuts saved. Select an app window to use them." : failures.joined(separator: "\n"), error: !failures.isEmpty)
        rebuildMenu()
    }
    private func perform(_ behavior: Behavior) {
        // Repeated presses while moving cannot interrupt a half-finished cycle step.
        guard !busy else { return }
        rememberFrontApp()
        verification += 1
        let ticket = verification
        do {
            let target = try engine.capture(lastApp)
            busy = true
            activeTargetPID = target.app.processIdentifier
            statusItem.button?.toolTip = "Window Flick: moving window…"
            preferences.window?.orderOut(nil)
            if !target.app.isActive && !target.app.activate(options: []) {
                throw WindowFailure.message("Could not activate the target app. Click its window and press your shortcut.")
            }
            engine.raise(target)
            waitForTarget(target, behavior: behavior, ticket: ticket, attempt: 0)
        } catch { report(error) }
    }
    private func report(_ error: Error) {
        busy = false
        let details = error.localizedDescription
        preferences.setStatus(String(details.split(separator: "\n").first ?? "Placement failed."), error: true, details: details)
        statusItem.button?.toolTip = "Window Flick: placement failed. Open Settings for details."
        showPreferences()
    }
    private func waitForTarget(_ target: WindowTarget, behavior: Behavior, ticket: Int, attempt: Int) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
            guard let self = self, self.verification == ticket else { return }
            let front = NSWorkspace.shared.frontmostApplication?.processIdentifier
            // Do not pull focus back if the user selected a different app.
            if let front = front, front != target.app.processIdentifier && front != ProcessInfo.processInfo.processIdentifier {
                self.busy = false
                return
            }
            guard front == target.app.processIdentifier, self.engine.isFocused(target.element, app: target.app) else {
                if attempt < 9 { self.waitForTarget(target, behavior: behavior, ticket: ticket, attempt: attempt + 1) }
                else { self.report(WindowFailure.message("The selected window did not become active. Click the window and use your shortcut.")) }
                return
            }
            do {
                try self.engine.execute(behavior, target: target, isCurrent: { [weak self] in
                    guard let self = self else { return false }
                    return self.verification == ticket && NSWorkspace.shared.frontmostApplication?.processIdentifier == target.app.processIdentifier && self.engine.isFocused(target.element, app: target.app)
                }) { [weak self] result in
                    guard let self = self, self.verification == ticket else { return }
                    self.busy = false
                    switch result {
                    case .success(let value):
                        let message = value.description + (value.limited ? " — adjusted to the app's minimum size." : " — done.")
                        self.preferences.setStatus(message, details: self.engine.details(app: value.appName, action: value.description, before: value.before, requested: value.requested, actual: value.actual, screens: value.screens))
                        self.statusItem.button?.toolTip = message
                    case .failure(let error):
                        if case MotionFailure.cancelled = error { return }
                        self.report(error)
                    }
                }
            } catch { self.report(error) }
        }
    }
    func applicationWillTerminate(_ notification: Notification) {
        preferences?.stopRecording()
        hotkeys.clear()
        if let appObserver = appObserver { NSWorkspace.shared.notificationCenter.removeObserver(appObserver) }
        if let screenObserver = screenObserver { NotificationCenter.default.removeObserver(screenObserver) }
    }
}

let application = NSApplication.shared
let delegate = AppDelegate()
application.delegate = delegate
application.run()
