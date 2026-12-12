import Foundation

/// What this build of MacServ includes. This is the full edition. `scripts/make-edition` makes a
/// cut-down copy of the source from an edition file: it rewrites this file (the apps it offers,
/// whether it loads community app profiles) and removes whole features, such as Sign-in, whose
/// code is fenced with compilation conditions (see Config/Edition.xcconfig).
enum Edition {
    /// The apps this edition offers, by id; nil offers every app.
    static let approvedApps: Set<String>? = ["docmost"]
    /// Load app profiles from the profiles repository.
    static let communityProfiles = false

    /// What the app is called on screen. A fork or edition changes this (make-edition's "product_name").
    static let productName = "MacServe Mini"
    /// True where the root helper and Homebrew do the work (the full edition); false in the sandboxed one.
    static let usesSystemServices = false

    static func allows(_ appID: String) -> Bool { approvedApps?.contains(appID) ?? true }

    /// The features compiled in, plus ALL_APPS (no approved list) and COMMUNITY_APPS: the
    /// conditions Help's `#if` lines and `requires:` use.
    static var conditions: Set<String> {
        var found = Set<String>()
        found.insert("DASHBOARD")
        if approvedApps == nil { found.insert("ALL_APPS") }
        if communityProfiles { found.insert("COMMUNITY_APPS") }
        return found
    }
}

/// Where MacServ's public repositories are. A fork changes these.
enum Links {
    static let owner = "MacOServe"
    static let appRepository = "https://github.com/\(owner)/macserv"
    static let profilesRepository = "https://github.com/\(owner)/macserv-apps"
    /// GitHub Pages, from the <owner>.github.io repository.
    static let website = "https://\(owner.lowercased()).github.io/"
    /// MacServ's releases, for its check for new versions. Only the full edition checks: a
    /// cut-down edition would be offered the full one, so it's updated the way it was installed.
    static var releasesAPI: String? {
        Edition.approvedApps == nil ? "https://api.github.com/repos/\(owner)/macserv/releases?per_page=30" : nil
    }
    /// The profiles repository's main branch, as a tarball.
    static var profilesArchive: String? { Edition.communityProfiles ? profilesRepository + "/archive/refs/heads/main.tar.gz" : nil }
}
