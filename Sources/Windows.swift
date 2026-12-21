import AppKit
import ApplicationServices

struct WindowTarget {
    let element: AXUIElement
    let app: NSRunningApplication
}
struct MoveResult {
    let limited: Bool
    let actual: CGRect
    let element: AXUIElement
    let requested: CGRect
    let description: String
    let appName: String
    let before: CGRect
    let screens: [CGRect]
}
enum WindowFailure: LocalizedError {
    case message(String)
    var errorDescription: String? { switch self { case .message(let text): return text } }
}

final class WindowEngine {
    private struct Record {
        let window: AXUIElement
        let actual: CGRect
        let behavior: Behavior
        let screens: [CGRect]
        let stage: CycleStage
    }
    private var cycles: [Record] = []

    func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success ? value : nil
    }
    func frame(_ element: AXUIElement) -> CGRect? {
        guard let p = attribute(element, kAXPositionAttribute), let s = attribute(element, kAXSizeAttribute),
              CFGetTypeID(p) == AXValueGetTypeID(), CFGetTypeID(s) == AXValueGetTypeID() else { return nil }
        var point = CGPoint.zero, size = CGSize.zero
        guard AXValueGetValue(p as! AXValue, .cgPoint, &point), AXValueGetValue(s as! AXValue, .cgSize, &size) else { return nil }
        guard point.x.isFinite, point.y.isFinite, size.width.isFinite, size.height.isFinite, size.width > 0, size.height > 0 else { return nil }
        return CGRect(origin: point, size: size)
    }
    func capture(_ app: NSRunningApplication?) throws -> WindowTarget {
        guard AXIsProcessTrusted() else { throw WindowFailure.message("Enable Window Flick in System Settings → Privacy & Security → Accessibility, then try again.") }
        guard let app = app, !app.isTerminated, app.processIdentifier != ProcessInfo.processInfo.processIdentifier else {
            throw WindowFailure.message("Click a window in another app first, then press a shortcut.")
        }
        let application = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(application, 0.8)
        guard let value = attribute(application, kAXFocusedWindowAttribute) ?? attribute(application, kAXMainWindowAttribute),
              CFGetTypeID(value) == AXUIElementGetTypeID() else { throw WindowFailure.message("No window found in \(app.localizedName ?? "that app"). Click an ordinary app window and try again.") }
        let element = value as! AXUIElement
        AXUIElementSetMessagingTimeout(element, 0.8)
        if attribute(element, "AXFullScreen") as? Bool == true {
            throw WindowFailure.message("Exit macOS full-screen mode first. Maximize here fills a normal window and keeps the menu bar and Dock available.")
        }
        return WindowTarget(element: element, app: app)
    }
    private func write(_ attribute: String, value: AXValue, target: AXUIElement) throws {
        let result = AXUIElementSetAttributeValue(target, attribute as CFString, value)
        guard result == .success else {
            throw WindowFailure.message("Window control failed: \(attribute) returned \(result.rawValue). Check Accessibility permission and try an ordinary resizable window.")
        }
    }
    func execute(_ behavior: Behavior, target: WindowTarget, isCurrent: @escaping () -> Bool,
                 completion: @escaping (Result<MoveResult, Error>) -> Void) throws {
        guard let current = frame(target.element) else { throw WindowFailure.message("That window is no longer available.") }
        for name in [kAXPositionAttribute, kAXSizeAttribute] {
            var settable: DarwinBoolean = false
            let status = AXUIElementIsAttributeSettable(target.element, name as CFString, &settable)
            if status == .success && !settable.boolValue {
                throw WindowFailure.message("This window does not allow \(name == kAXSizeAttribute ? "resizing" : "moving"). Select an ordinary app window.")
            }
        }
        let displays = NSScreen.screens
        let top = displays.first?.frame.maxY ?? 0
        let areas = displays.map { Layout.axRect($0.visibleFrame, primaryTop: top) }
        let record = cycles.first { CFEqual($0.window, target.element) }
        let previous = record.flatMap { $0.behavior == behavior && $0.screens == areas && Layout.matches(current, $0.actual) ? $0.stage : nil }
        guard let placement = Layout.plan(behavior, window: current, screens: areas, previous: previous, displayFrames: displays.map { Layout.axRect($0.frame, primaryTop: top) }) else { throw WindowFailure.message("No connected display found.") }
        // Discard stale progress; commit a new stage only after movement is verified.
        cycles.removeAll { CFEqual($0.window, target.element) }
        let driver = MotionDriver(read: {
            guard let rect = self.frame(target.element) else { throw WindowFailure.message("The selected window closed or stopped responding.") }
            return rect
        }, resize: { size in
            var size = size
            guard let value = AXValueCreate(.cgSize, &size) else { throw WindowFailure.message("Invalid window size.") }
            try self.write(kAXSizeAttribute, value: value, target: target.element)
        }, move: { point in
            var point = point
            guard let value = AXValueCreate(.cgPoint, &point) else { throw WindowFailure.message("Invalid window position.") }
            try self.write(kAXPositionAttribute, value: value, target: target.element)
        }, later: { delay, work in DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work) })
        let motion = WindowMotion(driver: driver, requested: placement.frame, area: areas[placement.screen], isCurrent: isCurrent) { result in
            switch result {
            case .success(let outcome):
                if let stage = placement.stage {
                    self.cycles.append(Record(window: target.element, actual: outcome.actual, behavior: behavior, screens: areas, stage: stage))
                    if self.cycles.count > 32 { self.cycles.removeFirst() }
                }
                completion(.success(MoveResult(limited: outcome.limited, actual: outcome.actual, element: target.element,
                    requested: placement.frame, description: "\(placement.action.title) · \(displays[placement.screen].localizedName)",
                    appName: target.app.localizedName ?? "App", before: current, screens: areas)))
            case .failure(let error):
                let actual = self.frame(target.element)
                if case MotionFailure.cancelled = error { completion(.failure(error)); return }
                completion(.failure(WindowFailure.message("\(error.localizedDescription)\n\(self.details(app: target.app.localizedName ?? "App", action: behavior.title, before: current, requested: placement.frame, actual: actual, screens: areas))")))
            }
        }
        motion.start()
    }
    func details(app: String, action: String, before: CGRect, requested: CGRect, actual: CGRect?, screens: [CGRect]) -> String {
        func rect(_ r: CGRect) -> String { String(format: "x=%.0f y=%.0f w=%.0f h=%.0f", Double(r.minX), Double(r.minY), Double(r.width), Double(r.height)) }
        let displayText = screens.enumerated().map { "Display \($0.offset + 1): \(rect($0.element))" }.joined(separator: "\n")
        return "Window Flick \(windowFlickVersion)\nmacOS: \(ProcessInfo.processInfo.operatingSystemVersionString)\nApp: \(app)\nAction: \(action)\nBefore: \(rect(before))\nRequested: \(rect(requested))\nActual: \(actual.map(rect) ?? "unavailable")\n\(displayText)"
    }
    func isFocused(_ element: AXUIElement, app: NSRunningApplication) -> Bool {
        guard let current = try? capture(app) else { return false }
        return CFEqual(current.element, element)
    }
    func raise(_ target: WindowTarget) {
        _ = AXUIElementPerformAction(target.element, kAXRaiseAction as CFString)
    }
    func resetCycles() { cycles.removeAll() }
}
