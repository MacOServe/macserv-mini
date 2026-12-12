import AppKit
import Foundation
import Observation
import ServiceManagement

/// Runs the bundled Caddy as this user, serving one folder the user picked. The spike's whole job:
/// show that a sandboxed app can embed a web server, serve a picked folder, and start at login.
@MainActor @Observable
final class SiteServer {
    private(set) var folder: URL?
    private(set) var isRunning = false
    private(set) var log = ""
    private(set) var loginItemEnabled = SMAppService.mainApp.status == .enabled
    var port = UserDefaults.standard.object(forKey: "port") as? Int ?? 8080 {
        didSet { UserDefaults.standard.set(port, forKey: "port") }
    }

    private var process: Process?
    private var scopedFolder: URL?   // the folder whose security-scoped access is open
    private let bookmarkKey = "folderBookmark"

    init() {
        folder = restoreBookmark()
        if UserDefaults.standard.bool(forKey: "running"), folder != nil { start() }
    }

    var address: URL? { URL(string: "http://localhost:\(port)/") }

    func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.prompt = "Serve This Folder"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        guard let data = try? url.bookmarkData(options: .withSecurityScope) else {
            append("Couldn't keep access to \(url.path).\n"); return
        }
        UserDefaults.standard.set(data, forKey: bookmarkKey)
        let wasRunning = isRunning
        stop()
        folder = url
        if wasRunning { start() }
    }

    func start() {
        guard !isRunning, let folder else { return }
        guard folder.startAccessingSecurityScopedResource() else {
            append("Access to \(folder.path) was refused; choose the folder again.\n"); return
        }
        scopedFolder = folder
        do {
            let caddyfile = try writeCaddyfile(serving: folder)
            let p = Process()
            p.executableURL = Bundle.main.bundleURL.appending(path: "Contents/Helpers/caddy")
            p.arguments = ["run", "--config", caddyfile.path, "--adapter", "caddyfile"]
            var env = ProcessInfo.processInfo.environment
            let support = try supportDirectory()
            env["XDG_DATA_HOME"] = support.appending(path: "data").path
            env["XDG_CONFIG_HOME"] = support.appending(path: "config").path
            p.environment = env
            let pipe = Pipe()
            p.standardOutput = pipe
            p.standardError = pipe
            pipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
                let data = handle.availableData
                guard !data.isEmpty, let text = String(data: data, encoding: .utf8) else { return }
                Task { @MainActor in self?.append(text) }
            }
            p.terminationHandler = { [weak self] proc in
                Task { @MainActor in
                    self?.append("Caddy stopped (status \(proc.terminationStatus)).\n")
                    self?.finished()
                }
            }
            try p.run()
            process = p
            isRunning = true
            UserDefaults.standard.set(true, forKey: "running")
            append("Serving \(folder.path) on port \(port).\n")
        } catch {
            append("Couldn't start Caddy: \(error.localizedDescription)\n")
            finished()
        }
    }

    func stop() {
        UserDefaults.standard.set(false, forKey: "running")
        process?.terminate()
    }

    func setLoginItem(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            append("Login item: \(error.localizedDescription)\n")
        }
        loginItemEnabled = SMAppService.mainApp.status == .enabled
    }

    // MARK: Private

    private func finished() {
        isRunning = false
        process = nil
        scopedFolder?.stopAccessingSecurityScopedResource()
        scopedFolder = nil
    }

    private func append(_ text: String) {
        log += text
        if log.count > 20_000 { log = String(log.suffix(15_000)) }
    }

    private func restoreBookmark() -> URL? {
        guard let data = UserDefaults.standard.data(forKey: bookmarkKey) else { return nil }
        var stale = false
        guard let url = try? URL(resolvingBookmarkData: data, options: .withSecurityScope,
                                 relativeTo: nil, bookmarkDataIsStale: &stale) else { return nil }
        if stale, let fresh = try? url.bookmarkData(options: .withSecurityScope) {
            UserDefaults.standard.set(fresh, forKey: bookmarkKey)
        }
        return url
    }

    private func supportDirectory() throws -> URL {
        let dir = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                              appropriateFor: nil, create: true)
        return dir.appending(path: "MacServe Mini")
    }

    private func writeCaddyfile(serving folder: URL) throws -> URL {
        let dir = try supportDirectory()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let text = """
        {
        \tadmin off
        \tauto_https off
        }

        :\(port) {
        \troot * "\(folder.path)"
        \tfile_server
        }

        """
        let file = dir.appending(path: "Caddyfile")
        try text.write(to: file, atomically: true, encoding: .utf8)
        return file
    }
}
