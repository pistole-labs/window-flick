import Foundation

// The same asynchronous mover runs against Accessibility and the test double.
struct MotionDriver {
    let read: () throws -> CGRect
    let resize: (CGSize) throws -> Void
    let move: (CGPoint) throws -> Void
    let later: (TimeInterval, @escaping () -> Void) -> Void
}
struct MotionOutcome {
    let actual: CGRect
    let limited: Bool
}
enum MotionFailure: LocalizedError {
    case cancelled, mismatch(CGRect)
    var errorDescription: String? {
        switch self {
        case .cancelled: return "Placement cancelled because the selected window changed."
        case .mismatch: return "The app did not accept the requested position or size. Use Copy details for the measured result."
        }
    }
}
final class WindowMotion {
    private let driver: MotionDriver
    private let requested: CGRect
    private let area: CGRect
    private let isCurrent: () -> Bool
    private let completion: (Result<MotionOutcome, Error>) -> Void
    private var finished = false
    private var prior: CGRect?
    init(driver: MotionDriver, requested: CGRect, area: CGRect, isCurrent: @escaping () -> Bool,
         completion: @escaping (Result<MotionOutcome, Error>) -> Void) {
        self.driver = driver; self.requested = requested; self.area = area
        self.isCurrent = isCurrent; self.completion = completion
    }
    private func finish(_ result: Result<MotionOutcome, Error>) {
        guard !finished else { return }
        finished = true
        completion(result)
    }
    private func step(after delay: TimeInterval = 0.12, _ work: @escaping () throws -> Void) {
        driver.later(delay) {
            guard !self.finished else { return }
            guard self.isCurrent() else { self.finish(.failure(MotionFailure.cancelled)); return }
            do { try work() } catch { self.finish(.failure(error)) }
        }
    }
    func start() {
        step(after: 0) {
            let old = try self.driver.read()
            // Shrink before crossing displays, then let the target app process each write.
            try self.driver.resize(CGSize(width: min(old.width, self.requested.width), height: min(old.height, self.requested.height)))
            self.pass(0)
        }
    }
    private func pass(_ attempt: Int) {
        step {
            try self.driver.move(self.requested.origin)
            self.step {
                try self.driver.resize(self.requested.size)
                self.step(after: 0.2) {
                    let actual = try self.driver.read()
                    // A minimum width can exceed a half-screen. Keep the selected edge aligned.
                    let origin = Layout.alignedOrigin(requested: self.requested, actual: actual.size, area: self.area)
                    try self.driver.move(origin)
                    self.inspect(attempt)
                }
            }
        }
    }
    private func inspect(_ attempt: Int) {
        step(after: 0.2) {
            let actual = try self.driver.read()
            if Layout.matches(actual, self.requested) {
                self.finish(.success(MotionOutcome(actual: actual, limited: false)))
            } else if attempt > 0, let prior = self.prior, Layout.matches(actual, prior),
                      Layout.isMinimumSizePlacement(actual, requested: self.requested, area: self.area) {
                self.finish(.success(MotionOutcome(actual: actual, limited: true)))
            } else if attempt < 2 {
                self.prior = actual
                self.pass(attempt + 1)
            } else {
                self.finish(.failure(MotionFailure.mismatch(actual)))
            }
        }
    }
}
