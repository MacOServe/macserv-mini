import Foundation
import Observation
import UserNotifications

/// Watches the services while MacServ is open (in a window or the menu bar): resource graphs,
/// alerts with notifications, and the daily update check.
@MainActor @Observable
final class Monitor {
    static let interval: Duration = .seconds(5)
    /// How much history the graphs keep (in memory, while MacServ runs).
    static let history: TimeInterval = 3600

    private(set) var samples: [String: [MetricSample]] = [:]
    /// Alerts currently showing (not dismissed).
    private(set) var alerts: [ServerAlert] = []

    var notificationsEnabled: Bool {
        didSet { UserDefaults.standard.set(notificationsEnabled, forKey: "notificationsEnabled") }
    }
    var dailyUpdateCheck: Bool {
        didSet { UserDefaults.standard.set(dailyUpdateCheck, forKey: "dailyUpdateCheck") }
    }

    private let services: [ServiceController]
    /// Services whose components are on (set by AppModel).
    var activeServices: () -> [ServiceController] = { [] }
    /// Run every 30 seconds after the alerts are worked out (Prevent sleep's state, and the web
    /// dashboard, which follows the alerts).
    var every30Seconds: (@MainActor () async -> Void)?

    /// Set by AppModel once it's initialised.
    var managedFormulae: () -> [String]

    private var task: Task<Void, Never>?
    private var tick = 0
    private var lastApacheStatus: (report: ApacheStatusReport, time: Date)?
    /// Raw alert ids from the previous check: an alert must be seen twice in a row before it
    /// shows, so a service restarting doesn't raise one.
    private var previousIDs: Set<String> = []
    private var dismissed: Set<String> = []
    private var announced: Set<String> = []

    init(services: [ServiceController], managedFormulae: @escaping () -> [String]) {
        self.services = services
        self.managedFormulae = managedFormulae
        let defaults = UserDefaults.standard
        notificationsEnabled = defaults.object(forKey: "notificationsEnabled") as? Bool ?? true
        dailyUpdateCheck = defaults.object(forKey: "dailyUpdateCheck") as? Bool ?? true
    }

    func start() {
        guard task == nil else { return }
        if notificationsEnabled { requestNotificationPermission() }
        task = Task { [weak self] in
            while !Task.isCancelled {
                await self?.poll()
                try? await Task.sleep(for: Self.interval)
            }
        }
    }

    /// Stops watching (when MacServ removes itself), once any check under way has finished,
    /// so nothing it does (rewriting the dashboard, restarting containers) happens afterwards.
    func stop() async {
        let running = task
        running?.cancel()
        task = nil
        await running?.value
    }

    func dismiss(_ alert: ServerAlert) {
        dismissed.insert(alert.id)
        alerts.removeAll { $0.id == alert.id }
    }

    func requestNotificationPermission() {
        // The async form: a completion closure written here would inherit the main actor and
        // trap when macOS calls it from a background queue.
        Task { _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) }
    }

    // MARK: - Polling

    private func poll() async {
        tick += 1
        let now = Date()
        // Clash checks start other programs, so they run every 30 seconds rather than every 5.
        let checkConflicts = tick % 6 == 1
        let services = activeServices()
        for controller in services { await controller.refreshStatus(includeConflicts: checkConflicts) }

        let ps = try? await ProcessRunner.run("/bin/ps", ProcessTable.psArguments)
        let table = ProcessTable.parse(ps?.stdout ?? "")
        for controller in services where controller.isRunning {
            let usage = table.usage(of: controller.daemonStatuses.values.compactMap(\.pid))
            var sample = MetricSample(time: now, cpu: usage.cpu, memoryMB: usage.memoryMB, processes: usage.processes)
            var series = samples[controller.id, default: []]
            series.append(sample)
            series.removeAll { now.timeIntervalSince($0.time) > Self.history }
            samples[controller.id] = series
        }

        updateAlerts()
        await checkForUpdatesIfDue()
        if tick % 6 == 3 { await every30Seconds?() }
    }

    private func updateAlerts() {
        var snapshot = MonitorSnapshot()
        snapshot.services = activeServices().filter(\.isPackageInstalled).map { controller in
            MonitorSnapshot.Service(
                name: controller.module.displayName,
                jobStates: controller.daemonStatuses.values.map(\.state),
                conflicts: controller.conflicts.filter(\.alerts).map(\.message),
                outdatedPackages: controller.outdatedFormulae
            )
        }
        if let values = try? URL(fileURLWithPath: "/").resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey, .volumeTotalCapacityKey]) {
            snapshot.freeDiskBytes = values.volumeAvailableCapacityForImportantUsage
            snapshot.totalDiskBytes = values.volumeTotalCapacity.map(Int64.init)
        }

        let raw = AlertRules.evaluate(snapshot)
        let rawIDs = Set(raw.map(\.id))
        // A dismissed alert comes back if the problem goes away and later returns.
        dismissed.formIntersection(rawIDs)
        // Likewise a notification: sent again if the problem goes away and comes back.
        announced.formIntersection(rawIDs)
        alerts = raw.filter { previousIDs.contains($0.id) && !dismissed.contains($0.id) }
        previousIDs = rawIDs

        for alert in alerts where !announced.contains(alert.id) {
            announced.insert(alert.id)
            if notificationsEnabled { notify(alert) }
        }
    }

    private func notify(_ alert: ServerAlert) {
        let content = UNMutableNotificationContent()
        content.title = alert.title
        content.body = alert.message
        if alert.severity == .critical { content.sound = .default }
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: alert.id, content: content, trigger: nil))
    }

    private func checkForUpdatesIfDue() async {
    }
}

/// Keeps the Mac awake with `caffeinate -dims` (display, idle, disk and, on mains power, system
/// sleep), run by launchd as one of MacServ's jobs. It carries on when MacServ is closed and
/// after a restart, until switched off.
@MainActor @Observable
final class KeepAwake {
    static let label = MSConstants.managedLabelPrefix + "keep-awake"

    private(set) var isOn = false
    private(set) var isWorking = false
    private(set) var lastError: String?

    private let helper: any ServiceHost
    private let activity: ActivityLog

    init(helper: any ServiceHost, activity: ActivityLog) {
        self.helper = helper
        self.activity = activity
    }

    func refresh() async {
        guard helper.isReady else { return }
        isOn = (try? await helper.daemonStatus(Self.label))?.state == .running
    }

    func set(_ on: Bool) async {
        isWorking = true
        lastError = nil
        defer { isWorking = false }
        do {
            if on {
                let spec = DaemonSpec(label: Self.label, programArguments: ["/usr/bin/caffeinate", "-dims"])
                try await helper.installDaemon(spec)
                try await helper.startDaemon(spec.label)
                activity.add("MacServ", "This Mac will stay awake (caffeinate -dims) until you turn Prevent sleep off.")
            } else {
                try await helper.removeDaemon(Self.label)
                activity.add("MacServ", "This Mac can sleep again.")
            }
        } catch {
            lastError = error.localizedDescription
        }
        await refresh()
    }
}
