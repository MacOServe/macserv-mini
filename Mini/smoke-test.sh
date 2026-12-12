#!/bin/bash
# Checks the built app serves a website and its dashboard from inside the sandbox, with no clicking:
# it seeds a website and the dashboard in the app's container, opens the app, and fetches the pages.
# The website is a folder inside the container (a folder you choose needs the open panel).
#
#   Mini/smoke-test.sh [path to MacServ Mini.app]    (default: the Debug build)
#
# It quits the app first (and when it's done). It replaces the app's websites and settings while it runs,
# so it keeps a copy of yours in a temporary folder and puts them back afterwards. Don't run it while the
# app is doing something you care about.
set -euo pipefail
cd "$(dirname "$0")/.."
APP="${1:-build/Build/Products/Debug/MacServ Mini.app}"
BUNDLE=com.macserv.mini
CONTAINER=~/Library/Containers/$BUNDLE/Data
SUPPORT="$CONTAINER/Library/Application Support/MacServ"
PREFS="$CONTAINER/Library/Preferences/$BUNDLE.plist"
PORT=8099
failed=0
BACKUP=$(mktemp -d)
# What the test replaces, relative to the container.
MINE=("Library/Application Support/MacServ" "Library/Preferences/$BUNDLE.plist")

quit() { pkill -f "MacServ Mini.app/Contents/MacOS" 2>/dev/null || true; sleep 2; }
# This app's own web server only (not another Caddy on this Mac): the process's program path, without its arguments.
caddy_pids() { ps -axo pid=,comm= | awk '/MacServ Mini.app\/Contents\/Helpers\/caddy$/ {print $1}'; }
BACKED_UP=0
restore() {
  [ "$BACKED_UP" = 1 ] || { rm -rf "$BACKUP"; return; }   # nothing was touched, so nothing to put back
  for item in "${MINE[@]}"; do
    rm -rf "$CONTAINER/$item"
    [ -e "$BACKUP/$item" ] && mkdir -p "$(dirname "$CONTAINER/$item")" && cp -Rp "$BACKUP/$item" "$CONTAINER/$item"
  done
  killall cfprefsd 2>/dev/null || true
  rm -rf "$BACKUP"
}
cleanup() {
  quit
  caddy_pids | xargs kill 2>/dev/null || true
  pkill -f 'valkey-server 127.0.0.1:6399' 2>/dev/null || true
  rm -f "$CONTAINER/Library/Logs/MacServ Mini/access-"*.log
  restore
}
# (Valkey renames its process, so it's found by its command line.)
vcount() { pgrep -f 'valkey-server 127.0.0.1:6399' | wc -l | tr -d ' '; }
check() { # description, command
  if eval "$2" >/dev/null 2>&1; then echo "ok   $1"; else echo "FAIL $1"; failed=1; fi
}
trap cleanup EXIT

[ -d "$APP" ] || { echo "No app at $APP; build it first." >&2; exit 2; }
quit
open "$APP"; sleep 3; quit    # makes the container if it's new
for item in "${MINE[@]}"; do
  [ -e "$CONTAINER/$item" ] && mkdir -p "$(dirname "$BACKUP/$item")" && cp -Rp "$CONTAINER/$item" "$BACKUP/$item"
done
BACKED_UP=1
rm -rf "$SUPPORT/data" "$SUPPORT/config" "$SUPPORT/valkey" "$SUPPORT/postgresql" "$SUPPORT/Caddyfile"
mkdir -p "$SUPPORT/dashboard/www"
echo "<h1>smoke test</h1>" > "$SUPPORT/dashboard/www/index.html"
echo "<h1>custom not found</h1>" > "$SUPPORT/dashboard/www/404.html"
ID=$(uuidgen)
PHP=""
if grep -q frankenphp "$APP/Contents/Resources/engine.txt" 2>/dev/null; then
  PHP=',"phpVersion":"built-in","folderListing":true'
  echo '<?php echo 6 * 7, " ", session_save_path();' > "$SUPPORT/dashboard/www/t.php"
  # SQLite needs nothing running: a database file in the website's own folder.
  echo '<?php $d = new PDO("sqlite:" . __DIR__ . "/smoke.sqlite"); $d->exec("create table if not exists t (n integer)"); $d->exec("insert into t values (7)"); echo $d->query("select sum(n) from t")->fetchColumn() >= 7 ? "sqlite ok" : "sqlite wrong";' > "$SUPPORT/dashboard/www/sql.php"
fi
SECURE=8098
LOCKED=$(uuidgen)
HASH=$(printf 'secret\nsecret\n' | Vendor/caddy hash-password 2>/dev/null || printf 'secret\nsecret\n' | Vendor/frankenphp hash-password)
# (Swift writes a dictionary keyed by UUID as a flat array: key, value, key, value.)
OPTSITE=$(uuidgen)
echo "[\"$OPTSITE\",{\"accessLog\":true,\"cors\":true,\"cache\":\"never\"}]" > "$SUPPORT/site-options.json"
echo "[\"$LOCKED\",{\"user\":\"smoke\",\"hash\":\"$HASH\"}]" > "$SUPPORT/site-logins.json"
echo "[{\"id\":\"$ID\",\"documentRoot\":\"$SUPPORT/dashboard/www\",\"port\":$PORT,\"isEnabled\":true$PHP},{\"id\":\"$(uuidgen)\",\"documentRoot\":\"$SUPPORT/dashboard/www\",\"port\":$SECURE,\"isEnabled\":true,\"https\":true,\"address\":\"127.0.0.1\"},{\"id\":\"$(uuidgen)\",\"port\":8097,\"isEnabled\":true,\"proxyTarget\":\"http://127.0.0.1:$PORT\",\"address\":\"127.0.0.1\"},{\"id\":\"$(uuidgen)\",\"documentRoot\":\"$SUPPORT/dashboard/www\",\"port\":8095,\"isEnabled\":true,\"domainName\":\"smoke.localhost\",\"address\":\"127.0.0.1\"},{\"id\":\"$OPTSITE\",\"documentRoot\":\"$SUPPORT/dashboard/www\",\"port\":8094,\"isEnabled\":true,\"notFoundPage\":\"404.html\",\"redirects\":[{\"id\":\"$(uuidgen)\",\"urlPath\":\"/old/*\",\"target\":\"/macserv.json\",\"permanent\":false}],\"address\":\"127.0.0.1\"},{\"id\":\"$LOCKED\",\"documentRoot\":\"$SUPPORT/dashboard/www\",\"port\":8096,\"isEnabled\":true,\"address\":\"127.0.0.1\"}]" > "$SUPPORT/sites.json"
echo "{\"websiteID\":\"$ID\",\"port\":$PORT,\"title\":\"Smoke test\"}" > "$SUPPORT/dashboard-mini.json"
VALKEY=""
[ -x "$APP/Contents/Helpers/valkey-server" ] && VALKEY=',"com.macserv.mini.valkey"' && echo '{"port":6399}' > "$SUPPORT/valkey.json"
POSTGRES=""
[ -x "$APP/Contents/Resources/postgres/bin/postgres" ] && POSTGRES=',"com.macserv.mini.postgresql"' && echo '{"port":5499}' > "$SUPPORT/postgresql.json"
plutil -insert servicesRunning -json "[\"com.macserv.mini.caddy\"$VALKEY$POSTGRES]" "$PREFS" 2>/dev/null \
  || plutil -replace servicesRunning -json "[\"com.macserv.mini.caddy\"$VALKEY$POSTGRES]" "$PREFS"
killall cfprefsd 2>/dev/null || true
open "$APP"
for _ in $(seq 1 20); do curl -sf -m 2 "http://127.0.0.1:$PORT/live/status.json" >/dev/null && break; sleep 1; done

check "the web server answers inside the sandbox" "curl -sf -m 3 http://127.0.0.1:$PORT/"
check "the dashboard page is written" "curl -sf -m 3 http://127.0.0.1:$PORT/ | grep -q '<html'"
check "the dashboard's content is written" "curl -sf -m 3 http://127.0.0.1:$PORT/macserv.json | grep -q 'Smoke test'"
sleep 3
check "the status is written, with the service running" "curl -sf -m 3 http://127.0.0.1:$PORT/live/status.json | grep -q '\"caddy\":\"running\"'"
if [ -n "$PHP" ]; then
  check "PHP runs inside the sandbox" "curl -sf -m 5 http://127.0.0.1:$PORT/t.php | grep -q '^42 '"
  check "PHP keeps a SQLite database in the website's folder" "curl -sf -m 5 http://127.0.0.1:$PORT/sql.php | grep -q 'sqlite ok'"
  check "PHP's session folder is inside the app's container" "curl -sf -m 5 http://127.0.0.1:$PORT/t.php | grep -q Containers/$BUNDLE"
fi
# HTTPS: the certificate comes from the app's own authority, which is what the exported certificate is.
ROOT="$SUPPORT/data/caddy/pki/authorities/local/root.crt"
check "HTTPS answers (certificate not checked)" "curl -skf -m 5 https://localhost:$SECURE/"
check "the authority's certificate was made" "[ -f '$ROOT' ]"
check "HTTPS is trusted with that certificate" "curl -sf -m 5 --cacert '$ROOT' https://localhost:$SECURE/"
# A forwarding website passes requests on to another program (here, the first website).
check "a forwarding website reaches the other program" "curl -sf -m 5 http://127.0.0.1:8097/macserv.json | grep -q 'Smoke test'"
# A website with a password refuses visitors without it.
check "a website with a password refuses a visitor without it" "[ \"\$(curl -s -o /dev/null -w '%{http_code}' -m 5 http://127.0.0.1:8096/)\" = 401 ]"
check "and lets in the right user name and password" "curl -sf -m 5 -u smoke:secret http://127.0.0.1:8096/"
check "and refuses a wrong password" "[ \"\$(curl -s -o /dev/null -w '%{http_code}' -m 5 -u smoke:wrong http://127.0.0.1:8096/)\" = 401 ]"
# Valkey, when it's in the app: it answers with its password and not without.
if [ -n "$VALKEY" ]; then
  for _ in $(seq 1 15); do [ -f "$SUPPORT/valkey/password" ] && break; sleep 1; done
  PW=$(cat "$SUPPORT/valkey/password" 2>/dev/null)
  ask() { printf "$1" | nc -w 2 127.0.0.1 6399; }
  check "Valkey answers PING with its password" "ask 'AUTH $PW\\r\\nPING\\r\\n' | grep -q PONG"
  check "Valkey refuses a connection without the password" "ask 'PING\\r\\n' | grep -q NOAUTH"
  check "Valkey is running as one process" "[ \$(vcount) = 1 ]"
fi
# PostgreSQL, when it's in the app: it sets up its data folder, then answers its protocol.
if [ -n "$POSTGRES" ]; then
  for _ in $(seq 1 40); do [ -f "$SUPPORT/postgresql/data/postmaster.pid" ] && break; sleep 1; done
  sleep 2
  check "PostgreSQL made its data folder" "[ -f '$SUPPORT/postgresql/data/PG_VERSION' ]"
  check "PostgreSQL answers its protocol" "printf '\\0\\0\\0\\10\\4\\322\\26\\57' | nc -w 2 127.0.0.1 5499 | head -c1 | grep -q '[NS]'"
fi
# A website with a host name answers to that name only.
check "a host-named website answers to its name" "curl -sf -m 5 http://smoke.localhost:8095/macserv.json | grep -q 'Smoke test'"
check "and not to other names" "! curl -sf -m 5 http://127.0.0.1:8095/macserv.json | grep -q 'Smoke test'"
# A "not found" page and a redirect.
check "a missing file shows the website's own page, with the 404 status" "[ \"\$(curl -s -m 5 -o /dev/null -w '%{http_code}' http://127.0.0.1:8094/nope)\" = 404 ] && curl -s -m 5 http://127.0.0.1:8094/nope | grep -q 'custom not found'"
check "a redirect sends visitors on" "[ \"\$(curl -s -m 5 -o /dev/null -w '%{http_code} %{redirect_url}' http://127.0.0.1:8094/old/page)\" = '302 http://127.0.0.1:8094/macserv.json' ]"
# Site options: compression, CORS, caching and an access log.
check "responses are compressed when asked" "curl -s -m 5 -H 'Accept-Encoding: gzip' -D - -o /dev/null http://127.0.0.1:8094/ | grep -qi 'content-encoding: gzip'"
check "CORS headers are sent" "curl -s -m 5 -D - -o /dev/null http://127.0.0.1:8094/ | grep -qi 'access-control-allow-origin: \\*'"
check "a CORS preflight is answered" "[ \"\$(curl -s -m 5 -X OPTIONS -o /dev/null -w '%{http_code}' http://127.0.0.1:8094/)\" = 204 ]"
check "caching is switched off when asked" "curl -s -m 5 -D - -o /dev/null http://127.0.0.1:8094/ | grep -qi 'cache-control: no-store'"
sleep 1
check "the access log records requests" "grep -q '8094\\|/nope\\|GET' '$CONTAINER/Library/Logs/MacServ Mini/access-8094.log'"
# Quitting stops the web server, and so does the app being force-quit (a watchdog in the job notices).
count() { caddy_pids | wc -l | tr -d ' '; }
check "one web server is running" "[ $(count) = 1 ]"
osascript -e 'tell application "MacServ Mini" to quit' >/dev/null 2>&1 || pkill -TERM -f "MacServ Mini.app/Contents/MacOS"
sleep 3
check "quitting the app stops the web server" "[ $(count) = 0 ]"
[ -n "$VALKEY" ] && check "and Valkey" "[ \$(vcount) = 0 ]"
open "$APP"; sleep 6
pkill -9 -f "MacServ Mini.app/Contents/MacOS"; sleep 4
check "force-quitting the app stops the web server too" "[ $(count) = 0 ]"
open "$APP"; sleep 8
check "the next launch starts exactly one web server" "[ $(count) = 1 ]"
check "and it answers" "curl -sf -m 3 http://127.0.0.1:$PORT/live/status.json"
exit $failed
