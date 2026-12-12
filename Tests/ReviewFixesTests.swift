import Foundation
import Testing

/// Checks for problems found reviewing the code, so they stay fixed.
struct ReviewFixesTests {

    @Test func backupsDontMixOrDeleteOtherBackups() throws {
        var job = BackupJob()
        job.name = "Photos"
        job.destination = "/Volumes/Backup"
        job.sources = ["/Users/Shared/a/Docs", "/Users/Shared/b/Docs"]
        #expect(throws: (any Error).self) { try job.validate() }
        job.kind = .archive
        try job.validate()
        // Cleans up only its own dated archives, and keeps a failed run's file out of them.
        #expect(job.commands.contains(#"photos-[0-9][0-9][0-9][0-9]-"#))
        #expect(!job.commands.contains(#""$DEST"/photos-*.tar.gz"#))
        #expect(job.commands.contains(#"-czf "$FILE.partial""#))
    }

    @Test func webDAVChangesNeedARealm() {
        var site = WebSite()
        site.domainName = "files.example.com"
        site.documentRoot = "/Users/Shared/Sites/files"
        site.webDAV = true
        let paths = ApachePaths(serverRoot: "/opt/homebrew/opt/httpd", mimeTypes: "/opt/homebrew/etc/httpd/mime.types",
                                originalConfig: "/opt/homebrew/etc/httpd/original/httpd.conf",
                                configDirectory: "/Library/Application Support/MacServ/apache", logsDirectory: "/Library/Logs/MacServ")
        let text = ApacheConfigRenderer.siteContent(site, paths: paths).joined(separator: "\n")
        #expect(text.contains("<LimitExcept \(ApacheConfigRenderer.browseMethods)>\n        Require all denied"))
    }

    /// A file that existed but couldn't be read back is never deleted by a rollback.
    @Test func rollbackKeepsFilesItCouldNotRead() async throws {
        struct BlindStore: ConfigStore {
            let local = LocalConfigStore()
            func read(_ path: String) async -> Data? { nil }
            func write(_ data: Data, to path: String, permissions: Int, group: String?) async throws {
                try await local.write(data, to: path, permissions: permissions, group: group)
            }
            func remove(_ path: String) async throws { try await local.remove(path) }
        }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("ms-rollback-\(UUID().uuidString.prefix(6))").path
        try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(atPath: folder) }
        let existing = folder + "/existing.conf", new = folder + "/new.conf"
        try Data("old".utf8).write(to: URL(fileURLWithPath: existing))
        await #expect(throws: (any Error).self) {
            try await ConfigTransaction.apply([ConfigFile(path: existing, contents: Data("bad".utf8)), ConfigFile(path: new, contents: Data("bad".utf8))],
                                              store: BlindStore()) { throw MacServError("check failed") }
        }
        #expect(FileManager.default.fileExists(atPath: existing))
        #expect(!FileManager.default.fileExists(atPath: new))
    }

    @Test func adHocBuildsPinTheExactApp() {
        // Matches nothing when the app's hash can't be read.
        let missing = CodeSigning.requirement(forIdentifier: "com.example.app", adHocBundle: URL(fileURLWithPath: "/nonexistent"))
        if CodeSigning.teamIdentifierOfCurrentProcess() == nil {
            #expect(missing.hasSuffix("and never"))
        }
        #expect(CodeSigning.codeHash(of: URL(fileURLWithPath: "/bin/ls"))?.count == 40)
    }

}
