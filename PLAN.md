# Plan

## Principles

- Passes Mac App Review: sandboxed, no privileged helper, no downloaded or generated executable code, everything that runs is signed inside the app bundle.
- Runs as the user. Ports above 1024 by default (8080, 8443); macOS lets non-root processes use lower ones, but the sandbox and review make that a later decision.
- Folders come from the open panel and are kept as security-scoped bookmarks.
- Servers start at login through `SMAppService.agent` (a per-user launch agent inside the bundle).
- Entitlements: `com.apple.security.app-sandbox`, `network.server`, `network.client`, `files.user-selected.read-write`, `files.bookmarks.app-scope`. Add nothing else without a reason.

## Scope for 1.0

| Area | What |
|---|---|
| Websites | Static sites and virtual hosts from picked folders, via a bundled Caddy |
| PHP | FrankenPHP (Caddy with PHP built in), embedded and run as the user; a per-website **Run PHP** switch. Done, tested in the sandbox |
| Databases | SQLite; MariaDB (or Postgres) run as the user, data in the container; backup and restore |
| HTTPS | Local certificates; Let's Encrypt through network calls |
| Dashboard | Tile page for sites and apps, with status, shown on the local network (Bonjour `.local`) |
| Apps | A small bundled catalogue: WordPress, FreshRSS, Kanboard, Vaultwarden (to be confirmed) |
| Tasks | Per-user scheduled backups and maintenance |
| Keeping it running | Start at login, restart on crash, logs |
| Help | In-app help |

## Out of scope

Containers, SMB/AFP/Time Machine, users and directory services, Homebrew management, `/etc/hosts` test addresses, DNS server, downloaded app profiles, anything needing root.

## Open questions

- Which engine per area (Caddy vs nginx; MariaDB vs Postgres), and the size of the bundle.
- Can each bundled app run unmodified in the sandbox (writes, child processes, sockets)? Test one at a time.
- Sharing code with MacServ: a Swift package for the views, dashboard and catalogue parser, or copy first and extract later.
- Name and bundle ID (working name: MacServe Mini).
- ~~Daily check for package updates~~: removed from Mini's Settings (no Homebrew packages). App updates come through the App Store, so Mini has no update check of its own.

## First step: a spike

A sandboxed app that embeds Caddy, serves a picked folder on 8080, starts at login, and builds, signs and notarises with a Mac App Store profile. This shows whether the sandbox, signing and review are workable before more is built.

## Publishing

`Mini/make-appstore.sh` archives and exports the signed package for App Store Connect. It hasn't been run yet. One-time setup in the Apple Developer account:

1. An App ID for `com.macserv.mini`, and an app record in App Store Connect.
2. An **Apple Distribution** certificate and a **Mac Installer Distribution** certificate (installed in the keychain).
3. A **Mac App Store** provisioning profile for the App ID (double-click it to install).

Then run it with `TEAM=<team id> PROFILE=<profile name> Mini/make-appstore.sh` and upload with Transporter. Known things for review: the app runs Caddy as a sandboxed child process and serves to the local network (explain this in the review notes), and the licence (GPLv3) needs a decision before submission.
