# 9Router Yolk — Pterodactyl Yolk Image

A **custom Pterodactyl Yolks Docker template** for [9Router](https://www.npmjs.com/package/9router):
image level, not an install script. 9Router, cloudflared, and an
interactive CLI menu are baked into the image.

```
ghcr.io/fikmds/9router-yolk:latest
ghcr.io/fikmds/9router-yolk:0.6.3
ghcr.io/fikmds/9router-yolk:node24
```

Multi-arch: `linux/amd64` + `linux/arm64`.

## Image contents

| Component | Version | Notes |
|---|---|---|
| Node.js | 24.24.0 LTS | base `node:24.24.0-bookworm-slim`, exact pin |
| 9Router | 0.6.3 baked | npm global in the image = fallback/rollback; runtime auto-updates to latest (see Version updates) |
| cloudflared | 2026.12.2 | official binary, sha256 verified at build time per arch |
| CLI `9router-egg` | — | interactive colored menu, OSC8 clickable links |

Pterodactyl yolks pattern: user `container`, `HOME=/home/container`,
`WORKDIR /home/container`, `STOPSIGNAL SIGINT`, tini PID 1, the
entrypoint expands `{{VARIABLE}}` from `$STARTUP` then `exec`s it.

## Quick start (egg)

1. Import `egg/egg-9router.json` in Admin → Eggs → Import Egg.
2. Create a server from the **9Router Eggs** egg. Suggested limits:
   RAM 768 MiB, swap 256, disk 2048 MiB (runtime updates need free
   disk >= DB+runtime snapshot estimate + 250 MB install / 100 MB
   sync; 1024 MiB still works but updates may be skipped when full),
   CPU 100%. Use a free allocation (avoid 20128 if the node host
   already runs 9Router on that port).
3. Fill in **Startup settings** (panel Startup tab):
   - `INITIAL_PASSWORD` required, strong, min. 16 characters. The
     tunnel does not run if it is empty/weak. This is the dashboard
     login password and the source of truth: whenever this value
     changes (or on first adoption), the next Start syncs the
     password stored in the database to it. To change the password,
     edit it here and Restart. A password changed only in
     Dashboard → Settings is kept until this value changes.
   - `TUNNEL_MODE=quick` (default): `*.trycloudflare.com` URL,
     changes on every restart, no SSE support (streaming API calls
     can break). No Cloudflare account needed.
   - `TUNNEL_MODE=named` + `TUNNEL_TOKEN` + `PUBLIC_URL`: fixed
     hostname on your own domain, SSE works. See
     [Cloudflare named tunnel (token)](#cloudflare-named-tunnel-token).
   - `TUNNEL_MODE=off`: no tunnel, dashboard is local only.
   - `NINEROUTER_VERSION=latest` (default) + `UPDATE_ON_START=true`
     (default): auto-update 9Router to the latest version on Start.
     Enter an exact `x.y.z` version to pin an upgrade/downgrade;
     a pin wins over `UPDATE_ON_START`. See Version updates.
   - `LANGUAGE=en` (default) or `id`: initial CLI language. The CLI
     menu has `10 language` / the `language`/`bahasa` command:
     `1 Bahasa Indonesia` / `2 English` applies instantly without a
     restart, is saved persistently, and wins over Startup
     `LANGUAGE` once chosen.
   - Others: `CLI_COLOR`, `CLI_MODE`, `TUNNEL_PROTOCOL`,
     `ENABLE_REQUEST_LOGS`, `HEAP_MB`.
4. Press Start. The egg install script only prepares the persistent
   data folder. On Start the CLI checks for a 9Router update first
   (step [1/4]), then tunnel, router, and health check ([2/4]-[4/4]).
   The console shows a status banner, clickable dashboard/API links,
   `[9ROUTER] READY`, then the `9router ❯` CLI menu:
   `1 status · 2 url · 3 upgrade · 4 settings · 5 restart ·
   6 restart-tunnel · 7 logs · 8 shell · 9 clear ·
   10 language · 0 help · stop`.
   Word commands (`status`, `url`, `upgrade`, `settings`, `restart`,
   `restart-tunnel`, `logs`, `shell`, `clear`, `language`/`bahasa`/
   `lang`, `help`, `stop`) work as aliases.
5. Open the dashboard link, log in with `INITIAL_PASSWORD`, and
   create an API key for `/v1` clients. The API always requires a
   key (`REQUIRE_API_KEY=true` is forced).

Persistent data lives in `/home/container/.9router/` (DB + secrets).
Reinstall does not delete it; a DB snapshot is taken before reinstall.

## Cloudflare named tunnel (token)

Use a named tunnel for a fixed hostname on your own domain. Unlike
the quick tunnel, the URL never changes and SSE/streaming works.

1. In the [Cloudflare dashboard](https://dash.cloudflare.com), open
   **Zero Trust → Networks → Tunnels → Create a tunnel**. Choose
   **Cloudflared** as the connector type and give it a name, e.g.
   `9router-myserver`.
2. Cloudflare shows install commands containing a **tunnel token**
   (the long value after `--token`). Copy that token. It is a
   secret: anyone who has it can run your tunnel. Never share it,
   never commit it, and do not paste it into chats or screenshots.
3. Add a **public hostname** to the tunnel:
   - Subdomain/domain: e.g. `9router` + `example.com`
     (the domain must be a zone in the same Cloudflare account).
   - Path: leave empty.
   - Service: `HTTP` → `127.0.0.1:<port>`, where `<port>` is the
     server's allocation port from the panel (the port shown in the
     console banner / server allocation). The tunnel runs inside
     the container, so it must point at the container's own
     `127.0.0.1` allocation port — not the node IP and not 20128
     unless that is the allocation.
4. In the panel **Startup** tab for the server, set:
   - `TUNNEL_MODE=named`
   - `TUNNEL_TOKEN=<token from step 2>`
   - `PUBLIC_URL=https://9router.example.com` (your hostname, no
     trailing slash)
5. **Restart** the server. The console banner should show
   `Tunnel ● named · http2 · port <port> · connected` and links to
   `https://9router.example.com/dashboard` and `/v1`.
6. Verify from outside:
   - `https://9router.example.com/api/health` → `{"ok":true}`
   - `https://9router.example.com/dashboard` → login page
   - `https://9router.example.com/v1/models` without an API key → 401
   Restart once more and confirm the hostname is unchanged.

Notes:

- If the token is wrong or the hostname points at the wrong port,
  the CLI does **not** silently fall back to a quick tunnel; fix the
  token/hostname and Restart.
- Rotating the token: refresh it in the Cloudflare dashboard tunnel
  page, paste the new value into `TUNNEL_TOKEN`, and Restart.
- The token is passed to cloudflared through the environment only —
  never in argv, logs, or the startup command.
- Quick vs named: quick needs no account but the URL changes every
  restart, is public to anyone who knows it, and does not support
  SSE. Named gives a fixed hostname on your domain with SSE, at the
  cost of keeping the token secret.

## Live CLI (no status txt file)

The banner/status/menu/submenus **never read static status text from
a txt file** (there is no `tunnel-url.txt`). Every render detects
live, at that moment:

- router/tunnel processes alive/dead (PID + zombie-aware) and the
  version of the process that is actually running, from
  `/proc/<pid>/cmdline` (`.local/9router-versions/<version>` vs the
  baked image) + `package.json`;
- router health (local `/api/health`), auto/pin/baked mode;
- active tunnel URL: quick from the latest cloudflared log at render
  time (a dead tunnel makes the old URL disappear), named from
  `PUBLIC_URL`;
- latest npm version from a **memory-only** cache, 5-minute TTL,
  shown with its data age (`just now`/`2m ago`/`10m ago · stale`);
  refreshed when status/banner opens if stale (failed attempts are
  throttled 60 seconds), never written to state;
- container RAM (cgroup, `/proc/meminfo` fallback), free disk +
  percent used, container + router uptime, active language + its
  source (saved menu choice vs Startup default).

Event refresh without redraw spam: the watchdog (all menus/submenus,
15-second cycle) only redraws the prompt/banner on an event — tunnel
recovered/URL changed, router healthy again, or a tunnel
auto-restart. Silent cycles print nothing. The interface is
terminal-width responsive (per-segment/word wrap aligned to the
column, narrow or wide), semantic colors, `NO_COLOR`/
`CLI_COLOR=false` = zero ESC bytes, OSC8 clickable links + plain
URL at column 0.

The small structured persistent state `.local/9router-state` holds
**only** language/version choices: `language`, `mode`, `pin`,
`active`, `prev`, `last_run`, `deny`, `pending_*`. Live status is
never stored. Deleting the state file returns the language to
Startup `LANGUAGE` and the version to the Startup variables.

Local test harness (no panel/fleet/network):
`tests/test-cli.sh` — id/en renders narrow+wide, dead/alive process
+ URL change simulation, persistent language switch, latest TTL,
watchdog events, `NO_COLOR`.

## Version updates

Default: **auto to the latest version**. The baked image version
(0.6.3) is the fallback/rollback, not the only version that can run.

- `NINEROUTER_VERSION=latest` + `UPDATE_ON_START=true` (egg
  defaults): on every Start the CLI checks `latest` on the npm
  registry and installs only when it is newer than the active
  version. Same/older latest = no download (no-op).
- `NINEROUTER_VERSION=x.y.z` (exact): pin that version, including
  downgrades. An explicit pin wins over `UPDATE_ON_START`.
- `UPDATE_ON_START=false`: no auto-update on Start; update manually
  from the CLI `upgrade` menu (submenu: `1 latest`, `2 pin`,
  `3 baked`, `4 check`, `0 back`, `[y/N]` confirmation).
- `upgrade` menu choices (pin/downgrade/baked/latest) are saved
  persistently in `.local/9router-state` and are **not overwritten**
  by the next Start; Startup variables are only the initial value
  when no state exists yet. To follow the Startup variables again,
  delete that state file (CLI `shell`/file manager) and Restart.
- Installed versions are atomic in `.local/9router-versions/<version>`
  (exclusive staging then rename, a corrupt destination is
  quarantined first; manually retrying a failed version force
  reinstalls it); at most the active + previous versions are kept.
  Before snapshotting there is a disk preflight: free space must be
  >= snapshot estimate (DB+runtime) + 250 MB for install / + 100 MB
  for runtime sync only, otherwise the update is skipped and the
  active version keeps running.
- A pin/target exactly equal to the baked version runs as baked (no
  duplicate install); mode/pin are preserved. The baked runtime is
  synced via the image postinstall hook on every switch to baked
  and before every rollback attempt.
- Before a version switch, a `.9router/db` + `.9router/runtime`
  snapshot is taken in `.local/9router-snapshot` (latest 1). The new
  version must pass the health gate (process alive, `/api/health`
  200, dashboard login, `/v1/models` responding 401/200); on failure
  the snapshot is restored and it rolls back automatically to the
  previous/baked version. A version that fails health is denylisted:
  not retried automatically until a newer version exists or it is
  tried manually from the menu. Downgrades can make data
  incompatible; the menu warns and snapshots first.
- A persistent pending marker (`pending_from/to/phase` in state) is
  written before snapshot/install/boot and cleared only after the
  version is healthy. Finding an unfinished marker at boot restores
  the snapshot first (boot/health phase: the candidate version is
  denylisted). A failed restore = the candidate is not run, tunnel
  off, `NOT READY`, snapshot+marker kept for manual repair then
  Restart.
- Latest check failure/offline = fall back to the active/baked
  version, the server still becomes READY.
- Honest time budgets (per-stage timeouts): latest check 6s, npm
  install 150s, runtime sync 90s, health gate 60s, tunnel up to
  ~70s (http2 retry), rollback per candidate sync 90 + health 60s
  (max 3 candidates), plus snapshot/restore which depends on
  DB+runtime size and disk speed. Worst-case boot/menu switch is
  about **12 minutes**; the common case (already latest / small
  install) is far faster. During a menu switch the router is down
  and the tunnel is left up.
- The `upgrade` menu restarts the router only; the tunnel stays up.
  The tunnel-only watchdog runs in the main menu **and every
  submenu** (upgrade/settings/logs/shell, including confirmation/pin
  prompts): a 15-second read cycle checks router health +
  cloudflared liveness, restarts the tunnel only, max 5 consecutive
  attempts, and shows the new URL banner; at the end of a healthy
  switch/router restart there is one immediate recovery attempt
  (sharing the same budget of 5). This covers cloudflared OOM-kills
  during memory spikes on switch/boot with small RAM, which used to
  not recover while the user sat in a submenu. When the watchdog
  restarts the tunnel, a quick-tunnel URL can change.

Updating the **baked** version (image fallback) still goes through a
new image:

1. Change `ARG NINEROUTER_VERSION` / `CLOUDFLARED_VERSION` (+
   cloudflared sha256 per arch) / Node base in
   `9router/Dockerfile`, and the version tag in
   `.github/workflows/build.yml`.
2. Push to `main` — GitHub Actions builds multi-arch and pushes GHCR.
3. In the panel: change/refresh the server image, Restart (data is
   kept). Wings does not auto-pull an existing `latest` tag, so pull
   the new image on the node first if needed.

Older servers still on `NINEROUTER_VERSION=0.6.3` +
`UPDATE_ON_START=false`: change both in the Startup tab to `latest`
+ `true` (or pick from the `upgrade` menu) to enable auto-update;
old values are not changed silently. Likewise, older servers keep
their saved `LANGUAGE` value and menu language choice: set
`LANGUAGE=en` + Restart, or use menu `10 language`, for English.

## Security

- The dashboard is exposed through a public tunnel: a strong
  password is required, the gate is fail-closed (weak password =
  tunnel off), the API always requires a key, 9Router binds
  `127.0.0.1` only.
- `INITIAL_PASSWORD` is the login password source of truth: when
  its value changes, the next Start syncs it into the database
  (old hash cleared with a DB backup first, then materialized via
  the official settings API and verified by logging in again). Anyone
  who can see the Startup tab can see the password and tunnel token
  — never share Startup screenshots.
- Secrets never enter argv/logs/the startup command; the tunnel
  token is passed through the environment. Update installs run npm
  with a locked environment (`env -i`, PATH+HOME only), the official
  npm registry is pinned, user/global config is ignored (`curl -q`
  also ignores `.curlrc`), install staging is exclusive (a planted
  `.npmrc` in old staging is verifiably removed, not used), the
  cache lives in staging then is deleted; password/token/secrets do
  not enter the npm environment.
- **npm trust boundary (important):** the locked environment only
  protects env, not the filesystem. Postinstall and runtime code
  from the npm 9router package (and its dependencies) runs as the
  same container user, so it **can read `.9router/` including the DB
  and `.secrets.env`** (JWT/API-key secret/salt) and provider API
  keys in the DB. Auto-latest means **trusting every future npm
  9router release automatically** without review. If that is not
  acceptable: pin an exact trusted version, or
  `UPDATE_ON_START=false` + manual menu upgrades after checking the
  release, or baked-only mode.
- Versions are only accepted as exact semver `x.y.z` or `latest`;
  other npm specs, paths, and metacharacters are rejected in the egg
  and CLI. Update paths reject symlinks and verify the target
  `package.json` version before execution.
- The CLI `shell` menu is full container access. Give console access
  only to people you fully trust.

## Local build

```bash
docker buildx build --platform linux/amd64,linux/arm64 \
  -t ghcr.io/fikmds/9router-yolk:latest ./9router
```

## License

MIT. 9Router and cloudflared belong to their respective projects.

## Related

- Pterodactyl egg: [github.com/fikmds/9Router-Egg-Pterodactyl](https://github.com/fikmds/9Router-Egg-Pterodactyl) — import-ready egg JSON + setup guide.
