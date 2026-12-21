import AppKit
import ApplicationServices
import ServiceManagement

// Draw the placement symbols with native vectors so they remain crisp at any scale.
private final class PlacementGlyph: NSView {
    let behavior: Behavior
    init(_ behavior: Behavior) { self.behavior = behavior; super.init(frame: .zero); setAccessibilityElement(false) }
    required init?(coder: NSCoder) { fatalError("Not used") }
    override func draw(_ dirtyRect: NSRect) {
        let tile = NSBezierPath(roundedRect: bounds.insetBy(dx: 1, dy: 1), xRadius: 9, yRadius: 9)
        NSColor.controlAccentColor.withAlphaComponent(0.09).setFill(); tile.fill()
        if behavior == .top || behavior == .bottom {
            for top in [false, true] {
                let rect = NSRect(x: 10, y: top ? 25 : 8, width: bounds.width - 20, height: 11)
                let outline = NSBezierPath(roundedRect: rect, xRadius: 2, yRadius: 2)
                NSColor.secondaryLabelColor.setStroke(); outline.lineWidth = 1.2; outline.stroke()
                if top == (behavior == .top) {
                    NSColor.controlAccentColor.withAlphaComponent(0.8).setFill()
                    NSBezierPath(roundedRect: rect.insetBy(dx: 2, dy: 2), xRadius: 1, yRadius: 1).fill()
                }
            }
            return
        }
        let screen = NSRect(x: 9, y: 12, width: bounds.width - 18, height: bounds.height - 24)
        NSColor.secondaryLabelColor.setStroke()
        let outline = NSBezierPath(roundedRect: screen, xRadius: 3, yRadius: 3)
        outline.lineWidth = 1.3; outline.stroke()
        NSColor.controlAccentColor.withAlphaComponent(0.8).setFill()
        var fill = screen.insetBy(dx: 3, dy: 3)
        switch behavior {
        case .left: fill.size.width = (screen.width - 6) / 2
        case .right:
            fill.size.width = (screen.width - 6) / 2; fill.origin.x = screen.midX
        case .top: fill.size.height = (screen.height - 6) / 2; fill.origin.y = screen.midY
        case .bottom: fill.size.height = (screen.height - 6) / 2
        case .cycle:
            if let image = NSImage(systemSymbolName: "arrow.triangle.2.circlepath", accessibilityDescription: nil) {
                image.draw(in: screen.insetBy(dx: 3, dy: 2)); return
            }
        }
        NSBezierPath(roundedRect: fill, xRadius: 1, yRadius: 1).fill()
    }
    override func viewDidChangeEffectiveAppearance() { super.viewDidChangeEffectiveAppearance(); needsDisplay = true }
}
private final class SettingsDocument: NSView {
    override var isFlipped: Bool { true }
}

final class PreferencesController: NSWindowController, NSWindowDelegate {
    var changeShortcut: ((Behavior, Shortcut?) -> Void)?
    var recordingChanged: ((Bool) -> Void)?
    var tryBehavior: ((Behavior) -> Void)?
    var resetShortcuts: (() -> Void)?
    private var settings = ShortcutSettings.defaults
    private var shortcutButtons: [Behavior: NSButton] = [:]
    private var statusLabel = NSTextField(wrappingLabelWithString: "")
    private var targetLabel = NSTextField(labelWithString: "Try target: choose a window in another app first")
    private var diagnosticText = ""
    private var permissionLabel = NSTextField(labelWithString: "")
    private var permissionDetail = NSTextField(labelWithString: "")
    private var permissionButton: NSButton!
    private var permissionIcon = NSImageView()
    private var statusIcon = NSImageView()
    private var testButtons: [NSButton] = []
    private var copyButton: NSButton!
    private var targetName: String?
    private var loginCheckbox: NSButton!
    private var loginDetail = NSTextField(wrappingLabelWithString: "")
    private var loginSettingsButton: NSButton!

    private var recording: Behavior?
    private var monitor: Any?

    init(settings: ShortcutSettings) {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 780, height: 740), styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        window.title = "Window Flick"
        window.titlebarAppearsTransparent = true
        window.contentMinSize = NSSize(width: 720, height: 560)
        window.backgroundColor = .windowBackgroundColor
        window.isReleasedWhenClosed = false
        super.init(window: window)
        self.settings = settings
        window.delegate = self
        window.center()
        buildContent()
    }
    required init?(coder: NSCoder) { fatalError("Not used") }
    private func button(_ title: String, action: Selector) -> NSButton {
        let value = NSButton(title: title, target: self, action: action)
        value.bezelStyle = .rounded
        return value
    }
    private func text(_ value: String, size: CGFloat, bold: Bool = false) -> NSTextField {
        let label = NSTextField(wrappingLabelWithString: value)
        label.font = bold ? .boldSystemFont(ofSize: size) : .systemFont(ofSize: size)
        return label
    }
    private func vertical(_ views: [NSView], spacing: CGFloat = 4) -> NSStackView {
        let stack = NSStackView(views: views)
        stack.orientation = .vertical; stack.alignment = .leading; stack.spacing = spacing
        return stack
    }
    private func horizontal(_ views: [NSView], spacing: CGFloat = 12) -> NSStackView {
        let stack = NSStackView(views: views)
        stack.orientation = .horizontal; stack.alignment = .centerY; stack.spacing = spacing
        return stack
    }
    private func symbol(_ name: String, color: NSColor = .secondaryLabelColor) -> NSImageView {
        let view = NSImageView()
        view.image = NSImage(systemSymbolName: name, accessibilityDescription: nil)
        view.contentTintColor = color
        view.widthAnchor.constraint(equalToConstant: 18).isActive = true
        view.heightAnchor.constraint(equalToConstant: 18).isActive = true
        view.setAccessibilityElement(false)
        return view
    }
    private func card(_ view: NSView, inset: CGFloat = 16) -> NSBox {
        let box = NSBox()
        box.boxType = .custom; box.titlePosition = .noTitle
        box.borderWidth = 0.5; box.cornerRadius = 12
        box.fillColor = .controlBackgroundColor; box.borderColor = .separatorColor
        box.contentViewMargins = .zero
        guard let content = box.contentView else { return box }
        view.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(view)
        NSLayoutConstraint.activate([
            view.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: inset),
            view.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -inset),
            view.topAnchor.constraint(equalTo: content.topAnchor, constant: inset),
            view.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -inset)
        ])
        return box
    }
    private func buildContent() {
        guard let content = window?.contentView else { return }
        let scroll = NSScrollView()
        scroll.drawsBackground = false; scroll.hasVerticalScroller = true; scroll.autohidesScrollers = true
        scroll.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(scroll)
        NSLayoutConstraint.activate([
            scroll.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            scroll.topAnchor.constraint(equalTo: content.topAnchor),
            scroll.bottomAnchor.constraint(equalTo: content.bottomAnchor)
        ])
        let document = SettingsDocument()
        document.translatesAutoresizingMaskIntoConstraints = false
        scroll.documentView = document
        document.widthAnchor.constraint(equalTo: scroll.contentView.widthAnchor).isActive = true
        let stack = vertical([], spacing: 18)
        stack.translatesAutoresizingMaskIntoConstraints = false
        document.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: document.leadingAnchor, constant: 28),
            stack.trailingAnchor.constraint(equalTo: document.trailingAnchor, constant: -28),
            stack.topAnchor.constraint(equalTo: document.topAnchor, constant: 22),
            stack.bottomAnchor.constraint(equalTo: document.bottomAnchor, constant: -24)
        ])
        func add(_ view: NSView) {
            stack.addArrangedSubview(view)
            view.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        }
        let icon = NSImageView(image: NSApp.applicationIconImage)
        icon.imageScaling = .scaleProportionallyUpOrDown
        icon.widthAnchor.constraint(equalToConstant: 58).isActive = true
        icon.heightAnchor.constraint(equalToConstant: 58).isActive = true
        icon.setAccessibilityElement(false)
        let heading = text("Window Flick", size: 27, bold: true)
        let subtitle = text("Move and resize windows with keyboard shortcuts.", size: 13)
        subtitle.textColor = .secondaryLabelColor
        let version = text(windowFlickVersion, size: 11)
        version.textColor = .tertiaryLabelColor
        let spacer = NSView(); spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        add(horizontal([icon, vertical([heading, subtitle], spacing: 6), spacer, version]))

        permissionIcon = symbol("lock.shield")
        permissionLabel.font = .systemFont(ofSize: 12, weight: .semibold)
        permissionDetail.font = .systemFont(ofSize: 11)
        permissionDetail.textColor = .secondaryLabelColor
        permissionButton = button("Enable access…", action: #selector(openPermission))
        let permissionText = vertical([permissionLabel, permissionDetail])
        permissionText.setContentHuggingPriority(.defaultLow, for: .horizontal)
        add(card(horizontal([permissionIcon, permissionText, permissionButton]), inset: 14))

        loginCheckbox = NSButton(checkboxWithTitle: "Open at login", target: self, action: #selector(toggleLoginItem(_:)))
        loginCheckbox.setAccessibilityLabel("Open Window Flick at login")
        loginDetail.font = .systemFont(ofSize: 11)
        loginDetail.textColor = .secondaryLabelColor
        let loginText = vertical([loginCheckbox, loginDetail], spacing: 5)
        loginText.setContentHuggingPriority(.defaultLow, for: .horizontal)
        loginSettingsButton = button("Login settings…", action: #selector(openLoginSettings))
        add(card(horizontal([symbol("power"), loginText, loginSettingsButton]), inset: 14))

        let title = text("Window shortcuts", size: 14, bold: true)
        let hint = text("Click a key combination to change it.", size: 11)
        hint.textColor = .secondaryLabelColor
        let sectionSpacer = NSView(); sectionSpacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        add(horizontal([title, sectionSpacer, hint]))
        let rows = vertical([], spacing: 0)
        let titles = ["Top monitor", "Bottom monitor", "Right half", "Left half", "Cycle all"]
        let subtitles = ["Move to the top monitor, maximized.", "Move to the bottom monitor, maximized.",
                         "Press again to move to the right monitor.", "Press again to move to the left monitor.",
                         "Top → bottom → right half → left half."]
        for (index, behavior) in Behavior.allCases.enumerated() {
            if index > 0 {
                let divider = NSBox(); divider.boxType = .separator
                rows.addArrangedSubview(divider)
                divider.widthAnchor.constraint(equalTo: rows.widthAnchor).isActive = true
                divider.heightAnchor.constraint(equalToConstant: 1).isActive = true
            }
            let glyph = PlacementGlyph(behavior)
            glyph.widthAnchor.constraint(equalToConstant: 44).isActive = true
            glyph.heightAnchor.constraint(equalToConstant: 44).isActive = true
            let detail = text(subtitles[index], size: 11); detail.textColor = .secondaryLabelColor
            let labels = vertical([text(titles[index], size: 13, bold: true), detail], spacing: 5)
            labels.setContentHuggingPriority(.defaultLow, for: .horizontal)
            let record = button("", action: #selector(startRecording(_:)))
            record.tag = index; record.font = .monospacedSystemFont(ofSize: 12, weight: .medium)
            record.widthAnchor.constraint(equalToConstant: 140).isActive = true
            record.setAccessibilityLabel("Change shortcut for " + behavior.title)
            record.toolTip = "Click to record. Include Control or Command. Escape cancels; Delete disables."
            shortcutButtons[behavior] = record
            let test = button("Try", action: #selector(testAction(_:)))
            test.tag = index; test.widthAnchor.constraint(equalToConstant: 46).isActive = true
            test.setAccessibilityLabel("Try " + behavior.title)
            testButtons.append(test)
            let row = horizontal([glyph, labels, record, test], spacing: 14)
            rows.addArrangedSubview(row)
            row.widthAnchor.constraint(equalTo: rows.widthAnchor).isActive = true
            row.heightAnchor.constraint(equalToConstant: 66).isActive = true
        }
        add(card(rows, inset: 12))
        targetLabel.font = .systemFont(ofSize: 11)
        targetLabel.textColor = .secondaryLabelColor
        targetLabel.lineBreakMode = .byTruncatingTail
        add(horizontal([symbol("cursorarrow.click"), targetLabel]))

        statusIcon = symbol("info.circle")
        statusLabel.font = .systemFont(ofSize: 11)
        statusLabel.maximumNumberOfLines = 3
        statusLabel.stringValue = "Select an app window, then use a shortcut."
        statusLabel.textColor = .secondaryLabelColor
        let statusRow = horizontal([statusIcon, statusLabel])
        statusLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)
        add(statusRow)

        let reset = button("Restore defaults", action: #selector(resetAction))
        copyButton = button("Copy details", action: #selector(copyDetails))
        copyButton.isEnabled = false
        let footerSpacer = NSView(); footerSpacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let footerHint = text("Runs quietly in your menu bar.", size: 11)
        footerHint.textColor = .tertiaryLabelColor
        add(horizontal([reset, copyButton, footerSpacer, footerHint], spacing: 10))
        render()
    }
    func update(_ settings: ShortcutSettings) { self.settings = settings; render() }
    func setTarget(_ name: String?) {
        targetName = name
        targetLabel.stringValue = name.map { "Try will use your selected window in " + $0 + "." } ?? "Select a window in another app to enable Try."
        targetLabel.toolTip = targetLabel.stringValue
        refreshPermission()
    }
    @objc private func copyDetails() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(diagnosticText, forType: .string)
        statusLabel.stringValue = "Details copied."
        statusLabel.textColor = .secondaryLabelColor
        statusIcon.image = NSImage(systemSymbolName: "checkmark.circle", accessibilityDescription: nil)
        statusIcon.contentTintColor = .systemGreen
    }
    func setStatus(_ message: String, error: Bool = false, details: String? = nil) {
        diagnosticText = details ?? message
        statusLabel.stringValue = message
        statusLabel.toolTip = message
        statusLabel.textColor = error ? .systemRed : .secondaryLabelColor
        statusIcon.image = NSImage(systemSymbolName: error ? "exclamationmark.circle" : "info.circle", accessibilityDescription: nil)
        statusIcon.contentTintColor = error ? .systemRed : .secondaryLabelColor
        copyButton?.isEnabled = !diagnosticText.isEmpty
    }
    func refreshPermission() {
        refreshLoginItem()
        let allowed = AXIsProcessTrusted()
        permissionLabel.stringValue = allowed ? "Ready to move windows" : "Allow window control"
        permissionDetail.stringValue = allowed ? "Accessibility access is enabled." : "Enable Window Flick in Accessibility settings."
        permissionIcon.image = NSImage(systemSymbolName: allowed ? "checkmark.circle.fill" : "lock.shield", accessibilityDescription: nil)
        permissionIcon.contentTintColor = allowed ? .systemGreen : .systemOrange
        permissionButton?.isHidden = allowed
        for button in testButtons {
            button.isEnabled = allowed && targetName != nil && recording == nil
            button.toolTip = !allowed ? "Enable window control first." : (targetName == nil ? "Select another app's window first." : "Try this action on the selected app window.")
        }
    }
    private func refreshLoginItem(errorMessage: String? = nil) {
        guard loginCheckbox != nil else { return }
        let status = SMAppService.mainApp.status
        loginCheckbox.state = (status == .enabled || status == .requiresApproval) ? .on : .off
        loginSettingsButton.isHidden = status != .requiresApproval
        let message: String
        switch status {
        case .enabled:
            message = "Window Flick will start quietly in the menu bar when you log in."
        case .requiresApproval:
            message = "Approval needed. Allow Window Flick in Login settings to finish enabling it."
        case .notRegistered:
            message = "Start Window Flick automatically when you log in to your Mac."
        case .notFound:
            message = "Open the installed Window Flick app from Applications, then try again."
        @unknown default:
            message = "Check Window Flick’s status in System Settings → General → Login Items."
        }
        loginDetail.stringValue = errorMessage ?? message
        loginDetail.textColor = errorMessage == nil ? .secondaryLabelColor : .systemRed
    }
    @objc private func toggleLoginItem(_ sender: NSButton) {
        stopRecording()
        do {
            if sender.state == .on {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            refreshLoginItem()
        } catch {
            refreshLoginItem(errorMessage: "Could not change Open at login: " + error.localizedDescription)
        }
    }
    @objc private func openLoginSettings() {
        stopRecording()
        SMAppService.openSystemSettingsLoginItems()
    }
    private func render() {
        for behavior in Behavior.allCases {
            let active = recording == behavior
            shortcutButtons[behavior]?.title = active ? "Press keys…" : settings.bindings[behavior.rawValue]?.label ?? "Set shortcut"
            shortcutButtons[behavior]?.contentTintColor = active ? .controlAccentColor : .labelColor
        }
        refreshPermission()
    }
    @objc private func startRecording(_ sender: NSButton) {
        guard Behavior.allCases.indices.contains(sender.tag) else { return }
        stopRecording()
        recording = Behavior.allCases[sender.tag]
        recordingChanged?(true)
        render()
        setStatus("Press a combination with Control or Command. Escape cancels; Delete clears.")
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self = self, let behavior = self.recording, self.window?.isKeyWindow == true else { return event }
            if event.keyCode == 53 { self.stopRecording(); self.setStatus("Shortcut unchanged."); return nil }
            if event.keyCode == 51 { self.stopRecording(); self.changeShortcut?(behavior, nil); return nil }
            let shortcut = Shortcut.from(event)
            guard shortcut.valid else { self.setStatus("Include Control or Command with another key.", error: true); return nil }
            self.stopRecording()
            self.changeShortcut?(behavior, shortcut)
            return nil
        }
    }
    func stopRecording() {
        guard recording != nil else { return }
        if let monitor = monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        recording = nil
        recordingChanged?(false)
        render()
    }
    @objc private func testAction(_ sender: NSButton) {
        stopRecording()
        guard Behavior.allCases.indices.contains(sender.tag) else { return }
        tryBehavior?(Behavior.allCases[sender.tag])
    }
    @objc private func resetAction() { stopRecording(); resetShortcuts?() }
    @objc private func openPermission() {
        stopRecording()
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        if !AXIsProcessTrustedWithOptions(options), let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") { NSWorkspace.shared.open(url) }
    }
    func windowDidResignKey(_ notification: Notification) { stopRecording() }
    func windowWillClose(_ notification: Notification) { stopRecording() }
    func windowDidBecomeKey(_ notification: Notification) { refreshPermission() }
    deinit { if let monitor = monitor { NSEvent.removeMonitor(monitor) } }
}
