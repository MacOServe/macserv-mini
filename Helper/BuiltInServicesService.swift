import Foundation

/// Switches macOS's own sharing services. Only the four in BuiltInService, only on or off.
extension HelperService {
    func setBuiltInService(name: String, enabled: Bool, reply: @escaping @Sendable (String?) -> Void) {
        reply(Self.perform {
            guard let service = BuiltInService(rawValue: name) else { throw MacServError("“\(name)” isn't a service MacServ manages.") }
            if let job = service.launchdJob {
                if enabled {
                    try Tool.check("/bin/launchctl", ["enable", "system/\(job.label)"])
                    if !Launchctl.isLoaded(job.label) { try Launchctl.bootstrapReliably(plistPath: job.plist, label: job.label) }
                } else {
                    if Launchctl.isLoaded(job.label) { try Launchctl.bootoutAndWait(job.label) }
                    try Tool.check("/bin/launchctl", ["disable", "system/\(job.label)"])
                }
                return
            }
            switch service {
            case .contentCaching:
                try Tool.check("/usr/bin/AssetCacheManagerUtil", [enabled ? "activate" : "deactivate"])
            case .printerSharing:
                try Tool.check("/usr/sbin/cupsctl", [enabled ? "--share-printers" : "--no-share-printers"])
            default:
                break
            }
        })
    }

    /// 0 means no limit.
    func setContentCacheLimit(bytes: Int64, reply: @escaping @Sendable (String?) -> Void) {
        reply(Self.perform {
            guard bytes == 0 || (bytes >= 10_000_000_000 && bytes <= 100_000_000_000_000) else {
                throw MacServError("Choose no limit, or a limit of at least 10 GB.")
            }
            try Tool.check("/usr/bin/defaults", ["write", "/Library/Preferences/com.apple.AssetCache", "CacheLimit", "-int", String(bytes)])
            _ = Tool.run("/usr/bin/AssetCacheManagerUtil", ["reloadSettings"])
        })
    }

    func flushContentCache(reply: @escaping @Sendable (String?) -> Void) {
        reply(Self.perform {
            try Tool.check("/usr/bin/AssetCacheManagerUtil", ["flushCache"])
        })
    }

    func setPrinterShared(name: String, shared: Bool, reply: @escaping @Sendable (String?) -> Void) {
        reply(Self.perform {
            try PrinterNames.validate(name)
            guard PrinterNames.parse(lpstat: Tool.run("/usr/bin/lpstat", ["-p"]).output).contains(name) else {
                throw MacServError("There's no printer called \(name).")
            }
            try Tool.check("/usr/sbin/lpadmin", ["-p", name, "-o", "printer-is-shared=\(shared ? "true" : "false")"])
        })
    }
}

