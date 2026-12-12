import SwiftUI

/// The parts of MacServ that can be switched off (and, later, swapped for alternatives).
enum Component: String, CaseIterable, Identifiable, Codable, Sendable {
    case web = "apache", php

    var id: String { rawValue }

    var title: String {
        switch self {
        case .web: "Web (Apache)"
        case .php: "PHP"
        }
    }

    var symbol: String {
        switch self {
        case .web: "globe"
        case .php: "chevron.left.forwardslash.chevron.right"
        }
    }

    var summary: String {
        switch self {
        case .web: "Websites, HTTPS, proxying and caching"
        case .php: "PHP for websites, through PHP-FPM (in Web's PHP tab)"
        }
    }

    /// Planned alternatives, shown so it's clear where they'll go.
    var alternatives: String? {
        switch self {
        case .web: "Nginx, Caddy"
        case .php: nil
        }
    }
}

/// Which components are on. Stored per Mac; everything is on unless switched off.
@MainActor @Observable
final class ComponentSettings {
    private(set) var disabled: Set<Component>

    /// Off until chosen (in the setup assistant or Components): the databases and Valkey. A Mac
    /// where one is already set up keeps it.
    static let databases: Set<Component> = []
    static let offForNewInstalls: Set<Component> = databases

    init() {
        let defaults = UserDefaults.standard
        var disabled = Set((defaults.stringArray(forKey: "disabledComponents") ?? []).compactMap(Component.init(rawValue:)))
        // Components this Mac hasn't seen before start as new installs do. (Before this list
        // was kept, every Mac had seen the first five.)
        let seen: Set<String> = defaults.stringArray(forKey: "knownComponents").map(Set.init)
            ?? (defaults.object(forKey: "disabledComponents") != nil ? ["apache", "php", "mariadb", "containers", "fileSharing"] : [])
        for component in Component.allCases where !seen.contains(component.rawValue)
            && Self.offForNewInstalls.contains(component) && !Self.isInUse(component) {
            disabled.insert(component)
        }
        self.disabled = disabled
        defaults.set(disabled.map(\.rawValue).sorted(), forKey: "disabledComponents")
        defaults.set(Component.allCases.map(\.rawValue), forKey: "knownComponents")
    }

    private static func isInUse(_ component: Component) -> Bool {
        switch component {
        default: false
        }
    }

    func isEnabled(_ component: Component) -> Bool { !disabled.contains(component) }

    func set(_ component: Component, enabled: Bool) {
        if enabled { disabled.remove(component) } else { disabled.insert(component) }
        UserDefaults.standard.set(disabled.map(\.rawValue).sorted(), forKey: "disabledComponents")
    }
}

