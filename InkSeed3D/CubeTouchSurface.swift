import SwiftUI
import UIKit

struct CubeTouchSurface: UIViewRepresentable {
    var begin: (CGPoint) -> Void
    var move: (CGPoint) -> Void
    var end: (CGPoint, TimeInterval) -> Void
    var cancel: () -> Void
    var orbit: (CGPoint, CGPoint) -> Void
    var pan: (CGPoint, CGPoint) -> Void
    var transform: (CGFloat, CGPoint, CGPoint) -> Void
    var finish: () -> Void

    func makeUIView(context: Context) -> TouchView {
        let view = TouchView()
        view.isMultipleTouchEnabled = true
        view.handlers = self
        return view
    }

    func updateUIView(_ view: TouchView, context: Context) {
        view.handlers = self
    }

    static func dismantleUIView(_ view: TouchView, coordinator: ()) {
        view.handlers = nil
    }

    final class TouchView: UIView {
        override var editingInteractionConfiguration: UIEditingInteractionConfiguration { .none }

        var handlers: CubeTouchSurface?
        private var touchesOnBoard: Set<UITouch> = []
        private var singleTouch: UITouch?
        private var engagedMultiTouch = false
        private var navigation: TwoFingerNavigation?
        private var engagedThreeFingerPan = false
        private var panCenter: CGPoint?

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
            touchesOnBoard.formUnion(touches)
            if touchesOnBoard.count > 1 {
                engagedMultiTouch = true
                cancelSingleTouch()
                resetNavigation()
            } else if !engagedMultiTouch, let touch = touches.first {
                singleTouch = touch
                handlers?.begin(touch.location(in: self))
            }
        }

        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
            if let singleTouch, touches.contains(singleTouch) {
                handlers?.move(singleTouch.location(in: self))
            } else if engagedThreeFingerPan {
                guard let previous = panCenter, let center = threeFingerCenter() else { return }
                panCenter = center
                handlers?.pan(previous, center)
            } else if let sample = twoFingerSample(),
                      let change = navigation?.advance(to: sample) {
                switch change {
                case let .orbit(from, to):
                    handlers?.orbit(from, to)
                case let .zoom(factor, from, to):
                    handlers?.transform(factor, from, to)
                }
            }
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
            if let singleTouch, touches.contains(singleTouch) {
                handlers?.end(singleTouch.location(in: self), singleTouch.timestamp)
                self.singleTouch = nil
            }
            removeTouches(touches)
        }

        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
            if let singleTouch, touches.contains(singleTouch) { cancelSingleTouch() }
            removeTouches(touches)
        }

        private func removeTouches(_ touches: Set<UITouch>) {
            touchesOnBoard.subtract(touches)
            if touchesOnBoard.isEmpty {
                engagedMultiTouch = false
                engagedThreeFingerPan = false
                handlers?.finish()
            }
            resetNavigation()
        }

        private func cancelSingleTouch() {
            guard singleTouch != nil else { return }
            singleTouch = nil
            handlers?.cancel()
        }

        private func resetNavigation() {
            if touchesOnBoard.count >= 3 { engagedThreeFingerPan = true }
            // Lifting one finger after a pan must not turn the remaining touches into an orbit.
            if engagedThreeFingerPan {
                navigation = nil
                panCenter = threeFingerCenter()
            } else {
                panCenter = nil
                navigation = twoFingerSample().map { TwoFingerNavigation(start: $0) }
            }
        }

        private func threeFingerCenter() -> CGPoint? {
            guard touchesOnBoard.count == 3 else { return nil }
            let points = touchesOnBoard.map { $0.location(in: self) }
            return CGPoint(x: points.reduce(0) { $0 + $1.x } / 3,
                           y: points.reduce(0) { $0 + $1.y } / 3)
        }

        private func twoFingerSample() -> TwoFingerNavigation.Sample? {
            guard touchesOnBoard.count == 2 else { return nil }
            let points = touchesOnBoard.map { $0.location(in: self) }
            return .init(center: CGPoint(x: (points[0].x + points[1].x) / 2,
                                         y: (points[0].y + points[1].y) / 2),
                         span: hypot(points[0].x - points[1].x, points[0].y - points[1].y))
        }
    }
}

struct TwoFingerNavigation {
    struct Sample {
        let center: CGPoint
        let span: CGFloat
    }

    enum Change {
        case orbit(CGPoint, CGPoint)
        case zoom(CGFloat, CGPoint, CGPoint)
    }

    private enum Mode { case orbit, zoom }
    private var mode: Mode?
    private var previous: Sample

    init(start: Sample) { previous = start }

    mutating func advance(to sample: Sample) -> Change? {
        if mode == nil {
            let translation = hypot(sample.center.x - previous.center.x, sample.center.y - previous.center.y)
            let spread = abs(sample.span - previous.span) / 2
            guard max(translation, spread) >= 6 else { return nil }
            // Once intent is clear, keep the same action until a finger lifts.
            mode = spread >= translation ? .zoom : .orbit
        }
        defer { previous = sample }
        switch mode {
        case .orbit: return .orbit(previous.center, sample.center)
        case .zoom: return .zoom(max(1, sample.span) / max(1, previous.span), previous.center, sample.center)
        case nil: return nil
        }
    }
}
