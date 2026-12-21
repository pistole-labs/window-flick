import Foundation

var checks = 0
func check(_ condition: @autoclosure () -> Bool, _ name: String) {
    guard condition() else { fatalError("FAIL: \(name)") }
    checks += 1
}
let a = CGRect(x: 0, y: 25, width: 1513, height: 900)
let upper = CGRect(x: 0, y: -1000, width: 1513, height: 1000)
let b = CGRect(x: -2560, y: 25, width: 2560, height: 900)
let c = CGRect(x: 1513, y: 25, width: 1920, height: 900)
let normal = CGRect(x: 100, y: 100, width: 700, height: 600)
let screens = [a, upper, b, c]
check(Layout.plan(.top, window: normal, screens: screens)?.frame == upper, "Top goes directly to top monitor")
check(Layout.plan(.top, window: upper, screens: screens)?.frame == upper, "Top is idempotent")
check(Layout.plan(.bottom, window: upper, screens: screens)?.frame == a, "Bottom chooses nearest horizontal match at bottom edge")
check(Layout.plan(.bottom, window: c, screens: screens)?.frame == c, "Already on bottom row stays on current monitor")
for (behavior, stage, right, neighbor) in [(Behavior.right, CycleStage.right, true, c), (.left, .left, false, b)] {
    let half = Layout.half(a, right: right)
    check(Layout.plan(behavior, window: normal, screens: screens)?.frame == half, "First side press stays on current display")
    check(Layout.plan(behavior, window: half, screens: screens)?.frame == half, "First press on existing half does not transfer")
    check(Layout.plan(behavior, window: half, screens: screens, previous: stage)?.frame == Layout.half(neighbor, right: right), "Repeat goes to matching half on side display")
    check(Layout.plan(behavior, window: Layout.half(neighbor, right: right), screens: screens, previous: stage)?.frame == Layout.half(neighbor, right: right), "No side neighbor stays put")
    check(Layout.plan(behavior, window: half, screens: [a, upper], previous: stage)?.frame == half, "Vertical monitor is not a horizontal neighbor")
    check(Layout.plan(behavior, window: half, screens: [a], previous: stage)?.frame == half, "Single-monitor repeat stays put")
}
check(Layout.plan(.cycle, window: normal, screens: [])?.screen == nil, "No displays")
check(Layout.currentScreen(CGRect(x: -2300, y: 100, width: 1000, height: 700), screens: screens) == 2, "Negative coordinates")
check(Layout.currentScreen(CGRect(x: 1450, y: 100, width: 900, height: 600), screens: screens) == 3, "Largest overlap")
check(Layout.currentScreen(CGRect(x: 6000, y: 0, width: 600, height: 500), screens: screens) == 3, "Offscreen nearest display")
let cocoa = CGRect(x: -2560, y: 300, width: 2560, height: 1400)
check(Layout.axRect(Layout.axRect(cocoa, primaryTop: 1000), primaryTop: 1000) == cocoa, "Coordinate conversion is reversible")
var window = normal
var previous: CycleStage?
for _ in 0..<3 {
    for (stage, expected) in [(CycleStage.top, upper), (.bottom, a), (.right, Layout.half(a, right: true)), (.left, Layout.half(a, right: false))] {
        let placement = Layout.plan(.cycle, window: window, screens: screens, previous: previous)!
        check(placement.stage == stage && placement.frame == expected, "Cycle follows actions 1 through 4")
        window = placement.frame; previous = placement.stage
    }
}
check(Layout.plan(.cycle, window: window, screens: screens)?.stage == .top, "Manual movement/reset restarts cycle at top")
check(Layout.plan(.top, window: normal, screens: [a])?.frame == a, "Single display top maximizes")
check(Layout.plan(.bottom, window: normal, screens: [a])?.frame == a, "Single display bottom maximizes")
let farther = c.offsetBy(dx: 2400, dy: 0)
check(Layout.horizontalNeighbor(current: 0, screens: [a, farther, c], right: true) == 2, "Nearest neighbor independent of display array order")
let offsetUpper = upper.offsetBy(dx: 100, dy: 0)
check(Layout.horizontalNeighbor(current: 0, screens: [a, offsetUpper], right: true) == nil, "Offset vertical monitor is not a side neighbor")
let raw = [CGRect(x: 0, y: 0, width: 1513, height: 1000), CGRect(x: 1513, y: 0, width: 1920, height: 1000)]
let usable = [raw[0].insetBy(dx: 0, dy: 50), raw[1].insetBy(dx: 0, dy: 20)]
check(Layout.plan(.top, window: normal, screens: usable, displayFrames: raw)?.screen == 0, "Dock/menu insets do not change monitor topology")
for width in 800...4000 {
    let screen = CGRect(x: -300, y: -200, width: CGFloat(width), height: 1000)
    let left = Layout.half(screen, right: false), right = Layout.half(screen, right: true)
    check(left.maxX == right.minX, "Halves share boundary")
    check(left.width + right.width == screen.width, "Halves cover screen exactly")
}
let defaults = ShortcutSettings.defaults
let saved = try JSONEncoder().encode(defaults)
let loaded = try JSONDecoder().decode(ShortcutSettings.self, from: saved)
check(loaded.bindings == defaults.bindings, "Shortcut JSON round trip")
var disabled = defaults
Behavior.allCases.forEach { _ = disabled.bindings.removeValue(forKey: $0.rawValue) }
let decodedDisabled = try JSONDecoder().decode(ShortcutSettings.self, from: JSONEncoder().encode(disabled))
check(decodedDisabled.bindings.isEmpty, "Disabled shortcuts stay disabled")
check(Set(defaults.bindings.values.map { "\($0.key):\($0.modifiers)" }).count == 5, "Default shortcuts are distinct")
check(defaults.bindings.values.allSatisfy { $0.valid }, "Defaults use supported key combinations")


let customCycle = Shortcut(key: 124, modifiers: defaults.bindings[Behavior.right.rawValue]!.modifiers)
let migrated = ShortcutSettings.migrated(ShortcutSettings(bindings: ["cycle": customCycle, "maximize": customCycle]))
check(migrated.bindings["cycle"] == customCycle, "Migration preserves custom cycle")
check(migrated.bindings["right"] == nil, "Migration disables conflicting new default")
check(migrated.bindings["top"] == defaults.bindings["top"], "Old unrelated actions not silently reassigned")
check(ShortcutSettings.migrated(ShortcutSettings(bindings: [:])).bindings["cycle"] == nil, "Disabled cycle stays disabled")

// Regression: clamped windows still advance when their actual result was verified.
let limitedLeft = CGRect(x: a.minX, y: a.minY, width: 900, height: a.height)
check(Layout.plan(.left, window: limitedLeft, screens: screens, previous: .left)?.frame == Layout.half(b, right: false), "Clamped half still transfers on repeat")
check(Layout.isMinimumSizePlacement(limitedLeft, requested: Layout.half(a, right: false), area: a), "Minimum width can be accepted")
let rightRequest = Layout.half(a, right: true)
let limitedRight = CGRect(origin: Layout.alignedOrigin(requested: rightRequest, actual: limitedLeft.size, area: a), size: limitedLeft.size)
check(limitedRight.maxX == a.maxX, "Minimum width right-aligns to screen edge")
check(Layout.isMinimumSizePlacement(limitedRight, requested: rightRequest, area: a), "Right minimum width accepted")
check(!Layout.isMinimumSizePlacement(normal, requested: a, area: a), "Unchanged smaller window is not successful maximize")
check(!Layout.isMinimumSizePlacement(limitedRight.offsetBy(dx: 100, dy: 0), requested: rightRequest, area: a), "Offscreen result rejected")
check(!Layout.isMinimumSizePlacement(limitedLeft.offsetBy(dx: 20, dy: 0), requested: Layout.half(a, right: false), area: a), "Wrong edge rejected")

final class FakeWindow {
    var rect = normal
    var queued: [() -> Void] = []
    var pending: [() -> Void] = []
    var minimum: CGFloat = 1
    var current = true
    var refuse = false
    var ignore = false
    var writes = 0
    var completions = 0
    var outcome: Result<MotionOutcome, Error>?
    func run(_ requested: CGRect, area: CGRect) {
        let driver = MotionDriver(read: { self.rect }, resize: { size in
            self.writes += 1
            if self.refuse { throw MotionFailure.mismatch(self.rect) }
            if !self.ignore { self.pending.append { self.rect.size = CGSize(width: max(self.minimum, size.width), height: size.height) } }
        }, move: { point in
            self.writes += 1
            if !self.ignore { self.pending.append { self.rect.origin = point } }
        }, later: { _, work in self.queued.append(work) })
        WindowMotion(driver: driver, requested: requested, area: area, isCurrent: { self.current }) {
            self.completions += 1; self.outcome = $0
        }.start()
    }
    func tick() {
        let pending = self.pending; self.pending.removeAll()
        pending.forEach { $0() }
        if !queued.isEmpty { queued.removeFirst()() }
    }
    func drain() {
        var ticks = 0
        while !queued.isEmpty { tick(); ticks += 1; check(ticks < 100, "Motion is bounded") }
    }
}
let delayed = FakeWindow()
delayed.run(b, area: b); delayed.drain()
if case .success(let outcome)? = delayed.outcome {
    check(Layout.matches(outcome.actual, b) && !outcome.limited, "Delayed writes reach other monitor")
} else { fatalError("Delayed window movement failed") }
check(delayed.completions == 1, "Completion exactly once")
let minimum = FakeWindow(); minimum.minimum = 900
minimum.run(rightRequest, area: a); minimum.drain()
if case .success(let outcome)? = minimum.outcome {
    check(outcome.limited && Layout.matches(outcome.actual, limitedRight), "Minimum-size result verified after retry")
} else { fatalError("Minimum size not handled") }
let ignored = FakeWindow(); ignored.ignore = true
ignored.run(a, area: a); ignored.drain()
if case .failure? = ignored.outcome { check(true, "Ignored writes fail") } else { fatalError("Ignored writes reported success") }
let refused = FakeWindow(); refused.refuse = true
refused.run(a, area: a); refused.drain()
check(refused.writes == 1 && refused.completions == 1, "Refused write stops transaction")
let cancelled = FakeWindow()
cancelled.run(b, area: b); cancelled.tick(); cancelled.current = false
let writesBeforeCancel = cancelled.writes
cancelled.drain()
check(cancelled.writes == writesBeforeCancel, "No writes after focus cancellation")
if case .failure(let error)? = cancelled.outcome, case MotionFailure.cancelled = error {
    check(true, "Cancellation reported")
} else { fatalError("Cancellation missing") }
print("\(checks) checks passed.")
