---
title: "Licences and acknowledgements"
symbol: doc.text
order: 20
---

MacServ Mini is open source under the Apache License 2.0 (see LICENSE and NOTICE in [its repository](https://github.com/MacOServe/macserv-mini)). It also contains the software below, each under its own licence. It is built into this app unchanged, and each project's source code is available from the address given.

1. **Caddy** 2.11 (Apache License 2.0), the web server: github.com/caddyserver/caddy
1. **FrankenPHP** 1.14 (MIT licence), which runs PHP inside Caddy: github.com/php/frankenphp
1. **PHP** 8.6 (PHP License 3.01): php.net
1. **Valkey** 9.2 (BSD 3-Clause licence), shown as Caching: github.com/valkey-io/valkey. It includes jemalloc, Lua, hiredis and other small libraries under permissive licences, listed in its COPYING file.
1. **Yams** (MIT licence), which reads YAML: github.com/jpsim/Yams

## Tips

- FrankenPHP's build contains many libraries, among them OpenSSL, curl, libxml2, ICU, SQLite, ImageMagick, FreeType, libsodium, libpq and libzip, mostly under permissive licences (BSD, MIT, Apache 2.0 or similar).
- A few are under the GNU Lesser General Public License: GMP, GNU gettext (libintl), GNU libiconv, QDBM and PHP's mbstring library. Their source code, and the build scripts FrankenPHP uses to link them into the program, are at github.com/php/frankenphp and static-php.dev. The licence texts are at gnu.org/licenses/lgpl-3.0.html and gnu.org/licenses/old-licenses/lgpl-2.1.html.
