import AppKit
import Foundation
import Network

@MainActor
final class WeatherRefreshScheduler {
    static let shared = WeatherRefreshScheduler()

    private var timer: Timer?
    private let pathMonitor = NWPathMonitor()
    private let monitorQueue = DispatchQueue(label: "com.crispvanelabs.nubilith.network-monitor")
    private var wakeObserver: NSObjectProtocol?
    private var onTriggerRefresh: (() -> Void)?
    private var wasOffline = false

    private init() {}

    func start(interval: RefreshInterval, onTriggerRefresh: @escaping () -> Void) {
        self.onTriggerRefresh = onTriggerRefresh
        rescheduleTimer(interval: interval)
        setupWakeObserverIfNeeded()
        setupNetworkMonitorIfNeeded()
    }

    func rescheduleTimer(interval: RefreshInterval) {
        timer?.invalidate()
        timer = nil

        guard interval.rawValue > 0 else { return }
        let seconds = TimeInterval(interval.rawValue * 60)
        timer = Timer.scheduledTimer(withTimeInterval: seconds, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.onTriggerRefresh?()
            }
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        if let wakeObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver)
            self.wakeObserver = nil
        }
        pathMonitor.cancel()
    }

    private func setupWakeObserverIfNeeded() {
        guard wakeObserver == nil else { return }
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.onTriggerRefresh?()
            }
        }
    }

    private func setupNetworkMonitorIfNeeded() {
        pathMonitor.pathUpdateHandler = { [weak self] path in
            let isSatisfied = (path.status == .satisfied)
            Task { @MainActor [weak self] in
                guard let self else { return }
                if isSatisfied && self.wasOffline {
                    self.onTriggerRefresh?()
                }
                self.wasOffline = !isSatisfied
            }
        }
        pathMonitor.start(queue: monitorQueue)
    }
}
