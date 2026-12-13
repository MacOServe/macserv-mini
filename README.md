# MacServ Mini

A small, sandboxed web and app server for your Mac, made for the Mac App Store. The companion to [MacServ](https://github.com/MacOServe/macserv), without the system-wide parts: no root helper, no Homebrew, no containers.

**Status:** working but not yet on the Mac App Store. It serves websites (HTTPS, passwords, redirects, forwarding to apps), runs PHP and Valkey (as "Caching"), and detects databases already on your Mac. See [PLAN.md](PLAN.md) for what's left, and [Mini/TESTING.md](Mini/TESTING.md) for a hand-testing checklist.

**This repository is generated.** Its source is [MacServ](https://github.com/MacOServe/macserv), cut down by `scripts/make-edition` with this repository's `edition.json`. Send changes and pull requests to MacServ, not here: they'd be overwritten the next time this copy is regenerated.

## What it's for

- **Home web:** serve your own sites and pages to your home network, with a dashboard.
- **Web apps:** run a small bundled set of self-hosted apps.
- **Dev server:** a local web server with PHP and a database, for building sites.

Everything runs as you, inside the app's sandbox, from folders you pick.

## How it's made

This repository is generated from [MacServ](https://github.com/MacOServe/macserv) by its edition script, using `edition.json` (no system services, so no root helper, Homebrew, containers or file sharing). To refresh it from a MacServ checkout next to this one:

```sh
../macserv/scripts/make-edition edition.json .
```

What's specific to Mini lives in `Mini/` (entitlements, and the scripts that fetch Caddy and embed it in the app) and is kept across refreshes. The sandboxed backend (`UserServiceHost`, `BundledPackages` and the Caddy `Web` module) is in MacServ's `App/Mini/`, compiled only when `SYSTEM_SERVICES` is off.

## Trying it

```sh
Mini/fetch-valkey.sh          # builds Valkey 9.2.2 from its official source (hash-checked) into Vendor/; the app offers Valkey only if it was built
Mini/fetch-engine.sh          # downloads and checks the pinned FrankenPHP (Caddy with PHP) into Vendor/
xcodegen generate
xcodebuild -scheme MacServ -configuration Debug -derivedDataPath build build
open "build/Build/Products/Debug/MacServ Mini.app"
```

The web server in the app is FrankenPHP (about 210 MB), which gives each website a **Run PHP** switch. `MINI_ENGINE=caddy` (for both `Mini/fetch-engine.sh` and the build) uses plain Caddy instead, about 40 MB and no PHP, which the app notices and then hides the switch.

`Mini/smoke-test.sh` checks, without clicking, that the built app serves a website and its dashboard from inside the sandbox.

In the app, open **Web**, then **Settings**, and add a folder as a website. Start it from the Web page and open the address shown.

## Licence

Apache License 2.0 (see LICENSE and NOTICE). The app bundles other open-source software under its own licences: Caddy (Apache 2.0), FrankenPHP (MIT) with PHP (PHP licence) and Valkey (BSD 3-clause).
