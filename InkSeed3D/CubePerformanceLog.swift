#if DEBUG
import os
import QuartzCore
import UIKit

/// Samples navigation only. One console line per second keeps logging off the frame hot path.
final class CubePerformanceLog {
    private let logger = Logger(subsystem: "Gazza.InkSeed3D", category: "CubePerformance")
    private let setupLogger = Logger(subsystem: "Gazza.InkSeed3D", category: "SetupTap")
    private var setupTap: (count: Int, released: TimeInterval, received: TimeInterval, added: TimeInterval)?
    private var link: CADisplayLink?
    private var windowStart = 0.0
    private var lastTick: CFTimeInterval?
    private var side = 0
    private var displayTicks = 0
    private var maxTickGap = 0.0
    private var canvasPasses = 0
    private var canvasTotal = 0.0
    private var maxCanvas = 0.0
    private var navigationUpdates = 0

    func recordNavigation(side: Int) {
        if link == nil {
            self.side = side
            windowStart = CACurrentMediaTime()
            let displayLink = CADisplayLink(target: DisplayTarget(owner: self), selector: #selector(DisplayTarget.tick(_:)))
            link = displayLink
            displayLink.add(to: .main, forMode: .common)
        }
        navigationUpdates += 1
    }

    func recordCanvas(seconds: CFTimeInterval) {
        guard link != nil else { return }
        canvasPasses += 1
        canvasTotal += seconds
        maxCanvas = max(maxCanvas, seconds)
    }

    func recordSetupTap(count: Int, released: TimeInterval, received: TimeInterval) {
        setupTap = (count, released, received, ProcessInfo.processInfo.systemUptime)
    }

    func recordSetupCanvas(count: Int, side: Int, began: TimeInterval) {
        guard let tap = setupTap, tap.count == count else { return }
        setupTap = nil
        let delivery = (tap.received - tap.released) * 1000
        let update = (tap.added - tap.received) * 1000
        let schedule = (began - tap.added) * 1000
        let drawing = (ProcessInfo.processInfo.systemUptime - began) * 1000
        setupLogger.notice("grid=\(side)x\(side) node=\(count) releaseDispatchMs=\(delivery, format: .fixed(precision: 2)) updateMs=\(update, format: .fixed(precision: 2)) canvasScheduleMs=\(schedule, format: .fixed(precision: 2)) canvasCPUMs=\(drawing, format: .fixed(precision: 2))")
    }

    func clearSetupTap() {
        setupTap = nil
    }

    func stop() {
        guard let link else { return }
        emit(at: CACurrentMediaTime(), minimumDuration: 0.2)
        link.invalidate()
        self.link = nil
        lastTick = nil
        resetWindow(at: 0)
    }

    private func tick(_ link: CADisplayLink) {
        if let lastTick { maxTickGap = max(maxTickGap, link.timestamp - lastTick) }
        lastTick = link.timestamp
        displayTicks += 1
        emit(at: CACurrentMediaTime(), minimumDuration: 1)
    }

    private func emit(at now: CFTimeInterval, minimumDuration: Double) {
        let duration = now - windowStart
        guard duration >= minimumDuration else { return }
        let displayRate = Double(displayTicks) / duration
        let canvasRate = Double(canvasPasses) / duration
        let navigationRate = Double(navigationUpdates) / duration
        let canvasAverage = canvasTotal * 1000 / Double(max(1, canvasPasses))
        let canvasWorst = maxCanvas * 1000
        let gap = maxTickGap * 1000
        logger.notice("grid=\(self.side)x\(self.side) displayTicks/s=\(displayRate, format: .fixed(precision: 1)) maxTickGapMs=\(gap, format: .fixed(precision: 1)) canvas/s=\(canvasRate, format: .fixed(precision: 1)) canvasCPUmsAvg=\(canvasAverage, format: .fixed(precision: 2)) canvasCPUmsMax=\(canvasWorst, format: .fixed(precision: 2)) navigationUpdates/s=\(navigationRate, format: .fixed(precision: 1))")
        resetWindow(at: now)
    }

    private func resetWindow(at now: CFTimeInterval) {
        windowStart = now
        displayTicks = 0
        maxTickGap = 0
        canvasPasses = 0
        canvasTotal = 0
        maxCanvas = 0
        navigationUpdates = 0
    }

    private final class DisplayTarget: NSObject {
        weak var owner: CubePerformanceLog?

        init(owner: CubePerformanceLog) { self.owner = owner }

        @objc func tick(_ link: CADisplayLink) {
            if let owner { owner.tick(link) } else { link.invalidate() }
        }
    }
}
#endif
