# Hand-testing MacServ Mini

`Mini/smoke-test.sh` covers the web server, HTTPS, passwords, redirects, headers, Valkey and SQLite from a script. This list is the part a script can't do: clicking. Tick off a section at a time; write what looks wrong next to the line.

Launch a fresh build: `xcodebuild … build`, then open `build/Build/Products/Debug/MacServ Mini.app`.

## First run
- [ ] Opens with a dashboard site already there and Web running (or one click to start it)
- [ ] Sidebar: Websites, Web, Valkey, Databases, Sharing, in a sensible order
- [ ] Quit and reopen: the websites that were on come back on

## Web > Settings
- [ ] Add Website… picks a folder; the row appears and scrolls into view
- [ ] Row is readable at the minimum window width (900) and wide
- [ ] Port stepper, On switch and Host name field change the site; Open shows the right page
- [ ] A host name like `blog.localhost` opens in Safari
- [ ] Share on the network / This Mac only: the other Mac or phone can (or can't) open it
- [ ] HTTPS: Open works; Export Certificate saves a file that Keychain Access opens
- [ ] Password…: sign-in prompt appears, right password works, a wrong one doesn't; turning it off removes the prompt
- [ ] Back Up…: pick a place, get a zip, open it and check the contents; a second backup doesn't overwrite the first
- [ ] Site Options…: custom 404 page, a redirect, compression, CORS, cache and access log each take effect; Cancel changes nothing
- [ ] Forward to an App…: the framework menu fills in a port; a running one is marked; the site passes requests through
- [ ] Remove deletes the row but not the folder

## Websites
- [ ] Green, orange and grey dots match reality (turn Web off, turn a site off)
- [ ] Open and Copy Link work (paste somewhere to check)
- [ ] Settings jumps to Web > Settings and that site
- [ ] Add a Website… goes to Web > Settings
- [ ] The login switch registers Mini in System Settings > General > Login Items; turning it off removes it
- [ ] Log out and in: Mini starts with no window, the menu bar item is there, and the sites answer

## Web > Graphs and Logs
- [ ] Tabs read Overview, Settings, Graphs, Logs
- [ ] Logs start at the left edge, follow new lines, and the access log shows a request after visiting a site

## Valkey
- [ ] Start, then the page shows its port and a password
- [ ] Copy the connection details and connect with `redis-cli` (if installed) using the password
- [ ] Stop really stops it (`pgrep -f valkey-server` finds nothing)

## Databases
- [ ] With Postgres, MariaDB or MySQL running elsewhere, the page shows each one as found; with none, it says so
- [ ] Refresh picks up a database started after the page opened

## Sharing
- [ ] Links listed match the sites; the System Settings buttons open Sharing and Network

## Menu bar and windows
- [ ] Closing the window leaves websites running; the menu bar item shows their state and reopens the window
- [ ] Quit stops everything: `pgrep -fl "caddy|frankenphp|valkey"` finds nothing
- [ ] Settings (Cmd-,) opens and the toggles stay as set after a relaunch
- [ ] Help opens and describes what is on screen

## Look
- [ ] Light and dark mode, and the larger text size in System Settings > Accessibility
- [ ] Dock icon and the About box show the Mini icon
