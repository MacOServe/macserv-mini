# MacServe Mini

A small, sandboxed web and app server for your Mac, made for the Mac App Store. The companion to [MacServ](https://github.com/MacOServe/macserv), without the system-wide parts: no root helper, no Homebrew, no containers.

**Status:** planning. Nothing is built yet; see [PLAN.md](PLAN.md).

## What it's for

- **Home web:** serve your own sites and pages to your home network, with a dashboard.
- **Web apps:** run a small bundled set of self-hosted apps.
- **Dev server:** a local web server with PHP and a database, for building sites.

Everything runs as you, inside the app's sandbox, from folders you pick.

## Trying the spike

```sh
scripts/fetch-caddy.sh        # downloads and checks the pinned Caddy into Vendor/
xcodegen generate
xcodebuild -scheme MacServeMini -configuration Debug -derivedDataPath build build
open "build/Build/Products/Debug/MacServe Mini.app"
```

Choose a folder, press Start, and open http://localhost:8080/. The app and Caddy are both sandboxed (`Config/*.entitlements`); Caddy is embedded and signed by `scripts/embed-caddy.sh`.
