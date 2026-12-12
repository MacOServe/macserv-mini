import AppKit
import Foundation
import Observation

/// The sandboxed edition's model: Web (Caddy inside the app) and what the screens every edition has need.
@MainActor @Observable
final class AppModel {
    let activity: ActivityLog
    let userHost: UserServiceHost
    let context: ServiceContext
    let services: [ServiceController]
    let components = ComponentSettings()
    let monitor: Monitor
    let keepAwake: KeepAwake
    let dashboard = MiniDashboard()
    /// New versions of the app (an edition that isn't the full one leaves this to its store).
    let appUpdates = AppUpdates()

    var host: any ServiceHost { userHost }
    let packages: any PackageSource = BundledPackages()

    var activeServices: [ServiceController] {
        services.filter { Component(rawValue: $0.id).map(components.isEnabled) ?? true }
    }

    var isShowingSetup = false

    init() {
        let activity = ActivityLog()
        let host = UserServiceHost()
        let context = ServiceContext(host: host, packages: packages, activity: activity)
        self.activity = activity
        self.userHost = host
        self.context = context
        var services = [ServiceController(module: CaddyModule(), context: context)]
        if ValkeyMiniModule.isBundled { services.append(ServiceController(module: ValkeyMiniModule(), context: context)) }
        if PostgresMiniModule.isBundled { services.append(ServiceController(module: PostgresMiniModule(), context: context)) }
        self.services = services
        keepAwake = KeepAwake(helper: host, activity: activity)
        monitor = Monitor(services: services, managedFormulae: { [] })
        monitor.activeServices = { [weak self] in self?.activeServices ?? [] }
        // Jobs are children of the app: they stop when it quits.
        NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.prepareToQuit() }
        }
        monitor.every30Seconds = { [weak self] in
            guard let self else { return }
            await self.dashboard.refresh(model: self)
        }
    }

    func controller(id: String) -> ServiceController? { services.first { $0.id == id } }

    private var started = false

    /// Runs once per launch (the window's task calls it, and windows can be reopened).
    func start() async {
        guard !started else { return }
        started = true
        // Websites that were on when the app last quit start again.
        let wanted = userHost.wasRunning
        for controller in services {
            let labels = (try? controller.module.daemons(in: context).map(\.label)) ?? []
            if labels.contains(where: wanted.contains) { await controller.start() } else { await controller.refreshStatus() }
        }
        await dashboard.refresh(model: self)
        monitor.start()
        appUpdates.start()
    }

    /// Stops the jobs for the app's quit; the ones that were running start again next time.
    func prepareToQuit() { userHost.stopAllForQuit() }
}
