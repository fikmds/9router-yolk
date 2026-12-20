# 9Router Yolk — Pterodactyl Yolk Image

Template **yolks Docker khusus Pterodactyl** untuk [9Router](https://www.npmjs.com/package/9router):
image level, bukan script install. 9Router, cloudflared, dan CLI menu
interaktif sudah terpasang di dalam image.

```
ghcr.io/fikmds/9router-yolk:latest
ghcr.io/fikmds/9router-yolk:0.6.3
ghcr.io/fikmds/9router-yolk:node24
```

Multi-arch: `linux/amd64` + `linux/arm64`.

## Isi image

| Komponen | Versi | Catatan |
|---|---|---|
| Node.js | 24.24.0 LTS | base `node:24.24.0-bookworm-slim`, pin persis |
| 9Router | 0.6.3 baked | npm global di image = fallback/rollback; runtime auto-update ke latest (lihat Update versi) |
| cloudflared | 2026.12.2 | binary resmi, sha256 diverifikasi saat build per arch |
| CLI `9router-egg` | — | menu interaktif berwarna, link OSC8 clickable |

Pola yolks Pterodactyl: user `container`, `HOME=/home/container`,
`WORKDIR /home/container`, `STOPSIGNAL SIGINT`, tini PID 1, entrypoint
meng-expand `{{VARIABLE}}` dari `$STARTUP` lalu `exec`.

## Cara pakai (egg)

1. Import `egg/egg-9router.json` di Admin → Eggs → Import Egg.
2. Buat server dari egg **9Router Eggs**. Saran limit: RAM 768 MiB,
   swap 256, disk 2048 MiB (update runtime butuh disk bebas
   >= estimasi snapshot DB+runtime + 250 MB install / 100 MB
   sync; disk 1024 MiB tetap jalan tapi update bisa dilewati
   bila penuh), CPU 100%. Allocation bebas (hindari 20128
   bila host node sudah menjalankan 9Router di port itu).
3. Isi **Startup settings** (tab Startup panel):
   - `INITIAL_PASSWORD` wajib, kuat, min. 16 karakter. Tunnel tidak
     jalan bila kosong/lemah. Hanya password login pertama; ganti
     berikutnya di Dashboard → Settings.
   - `TUNNEL_MODE=quick` (default): URL `*.trycloudflare.com`, berubah
     tiap restart, tidak mendukung SSE (streaming API bisa putus).
   - `TUNNEL_MODE=named` + `TUNNEL_TOKEN` + `PUBLIC_URL`: hostname
     tetap untuk produksi. Di dashboard Cloudflare arahkan hostname ke
     `http://127.0.0.1:<port alokasi server>`.
   - `TUNNEL_MODE=off`: tanpa tunnel, dashboard hanya lokal.
   - `NINEROUTER_VERSION=latest` (default) + `UPDATE_ON_START=true`
     (default): auto-update 9Router ke versi latest saat Start.
     Isi versi eksak `x.y.z` untuk pin upgrade/downgrade tertentu;
     pin mengalahkan `UPDATE_ON_START`. Lihat Update versi.
   - `LANGUAGE` id/en = bahasa default awal CLI. Di menu CLI ada
     `10 language` / perintah `language`/`bahasa`: pilihan
     `1 Bahasa Indonesia` / `2 English` langsung berlaku tanpa
     restart, tersimpan persisten, dan menang atas Startup
     `LANGUAGE` setelah dipilih.
   - Lainnya: `CLI_COLOR`, `CLI_MODE`,
     `TUNNEL_PROTOCOL`, `ENABLE_REQUEST_LOGS`, `HEAP_MB`.
4. Start. Install script egg hanya menyiapkan folder data persisten.
   Saat Start, CLI mengecek update 9Router dulu (langkah [1/4]),
   lalu tunnel, router, dan health check ([2/4]-[4/4]). Di console
   muncul banner status, link dashboard/API yang bisa dipencet,
   `[9ROUTER] READY`, lalu menu CLI `9router ❯`:
   `1 status · 2 url · 3 upgrade · 4 settings · 5 restart ·
   6 restart-tunnel · 7 logs · 8 shell · 9 clear ·
   10 language · 0 help · stop` (nomor lama tidak digeser;
   bahasa ditambah sebagai 10 agar muscle memory aman, juga
   bisa dari `settings` submenu pilihan 3).
   Kata perintah lama (`status`, `url`, `settings`, `restart`,
   `restart-tunnel`, `logs`, `shell`, `clear`, `help`, `stop`)
   plus `language`/`bahasa`/`lang`
   tetap berlaku sebagai alias.
5. Buka link dashboard, login, buat API key untuk client `/v1`.
   API wajib key (`REQUIRE_API_KEY=true` dipaksa).

Data persisten di `/home/container/.9router/` (DB + secrets).
Reinstall tidak menghapusnya; snapshot DB dibuat sebelum reinstall.

## CLI live (tanpa file status txt)

Banner/status/menu/submenu **tidak membaca teks status statis dari
file txt** (tidak ada `tunnel-url.txt`). Setiap tampil, CLI mendeteksi
langsung saat itu juga:

- proses router/tunnel hidup/mati (PID + zombie-aware) dan versi
  proses yang benar-benar jalan dari `/proc/<pid>/cmdline`
  (`.local/9router-versions/<versi>` vs baked image) + `package.json`;
- health router (`/api/health` lokal), mode auto/pin/baked;
- URL tunnel aktif: quick dari log cloudflared terakhir saat render
  (tunnel mati = URL lama otomatis hilang), named dari `PUBLIC_URL`;
- latest npm dari cache **memori saja** TTL 5 menit, ditampilkan
  beserta umur data (`baru saja`/`2m lalu`/`10m lalu · basi`);
  refresh saat status/banner dibuka bila basi (percobaan gagal
  di-throttle 60 detik), tidak pernah ditulis ke state;
- RAM container (cgroup, fallback `/proc/meminfo`), disk bebas +
  persen terpakai, uptime container + router, bahasa aktif + sumbernya
  (pilihan menu tersimpan vs default Startup).

Refresh event tanpa spam redraw: watchdog (semua menu/submenu, siklus
15 detik) hanya menggambar ulang prompt/banner bila ada event —
tunnel pulih/URL berubah, router sehat lagi, atau auto-restart
tunnel. Siklus diam tidak mencetak apa pun. Interface responsif
lebar terminal (wrap per segmen/kata sejajar kolom, sempit maupun
lebar), warna semantik, `NO_COLOR`/`CLI_COLOR=false` = nol byte ESC,
link OSC8 clickable + URL polos kolom 0 tetap.

State persisten kecil terstruktur `.local/9router-state` **hanya**
pilihan bahasa/versi: `language`, `mode`, `pin`, `active`, `prev`,
`last_run`, `deny`, `pending_*`. Status live tidak pernah disimpan.
Menghapus file state mengembalikan bahasa ke Startup `LANGUAGE` dan
versi ke variabel Startup.

Test harness lokal (tanpa panel/fleet/jaringan):
`tests/test-cli.sh` — render id/en sempit+lebar, simulasi proses
mati/hidup + URL berubah, bahasa switch persisten, TTL latest,
watchdog event, `NO_COLOR`.

## Update versi

Default: **auto ke versi latest**. Versi baked di image (0.6.3)
adalah fallback/rollback, bukan satu-satunya versi yang bisa jalan.

- `NINEROUTER_VERSION=latest` + `UPDATE_ON_START=true` (default
  egg): tiap Start, CLI mengecek `latest` di registry npm dan
  menginstall hanya bila lebih baru dari versi aktif. Bila latest
  sama/lebih lama, tidak ada download (no-op).
- `NINEROUTER_VERSION=x.y.z` (eksak): pin versi itu, termasuk
  downgrade. Pin eksplisit mengalahkan `UPDATE_ON_START`.
- `UPDATE_ON_START=false`: tidak auto-update saat Start; update
  manual lewat menu CLI `upgrade` (submenu: `1 latest`, `2 pin`,
  `3 baked`, `4 check`, `0 back`, konfirmasi `[y/N]`).
- Pilihan menu `upgrade` (pin/downgrade/baked/latest) tersimpan
  persisten di `.local/9router-state` dan **tidak ditimpa** Start
  berikutnya; variabel Startup hanya nilai awal saat state belum
  ada. Untuk kembali mengikuti variabel Startup, hapus file state
  itu (menu `shell`/file manager) lalu Restart.
- Versi terinstall atomik di `.local/9router-versions/<versi>`
  (staging eksklusif lalu rename, dest korup di-quarantine dulu;
  retry manual versi yang pernah gagal = install ulang paksa);
  disimpan maks versi aktif + sebelumnya. Sebelum snapshot ada
  preflight disk: bebas harus >= estimasi snapshot (DB+runtime)
  + 250 MB untuk install / + 100 MB untuk sync runtime saja,
  bila kurang update dilewati dan versi aktif tetap jalan.
- Pin/target yang sama persis dengan versi baked dieksekusi
  sebagai baked (tanpa install duplikat); mode/pin tetap
  dipertahankan. Runtime baked di-sync lewat hook postinstall
  image setiap pindah ke baked dan sebelum tiap percobaan
  rollback.
- Sebelum ganti versi, snapshot `.9router/db` + `.9router/runtime`
  dibuat di `.local/9router-snapshot` (1 terakhir). Versi baru
  harus lolos health gate (proses hidup, `/api/health` 200,
  dashboard login, `/v1/models` merespons 401/200); bila gagal,
  snapshot direstore dan rollback otomatis ke versi
  sebelumnya/baked. Versi yang gagal health masuk denylist:
  tidak dicoba lagi otomatis sampai ada versi lebih baru atau
  dicoba manual dari menu. Downgrade bisa membuat data tidak
  kompatibel; menu memberi peringatan + snapshot dulu.
- Marker pending persisten (`pending_from/to/phase` di state)
  ditulis sebelum snapshot/install/boot dan dibersihkan hanya
  setelah versi sehat. Boot menemukan marker belum selesai =
  snapshot direstore dulu (fase boot/health: versi kandidat
  masuk denylist). Restore gagal = kandidat tidak dijalankan,
  tunnel mati, `NOT READY`, snapshot+marker dipertahankan
  untuk perbaikan manual lalu Restart.
- Cek latest gagal/offline = fallback versi aktif/baked, server
  tetap READY.
- Budget waktu jujur (timeout per tahap): cek latest 6 dtk,
  install npm 150 dtk, sync runtime 90 dtk, health gate 60 dtk,
  tunnel s.d. ~70 dtk (retry http2), rollback per kandidat
  sync 90 + health 60 dtk (maks 3 kandidat), ditambah
  snapshot/restore yang tergantung ukuran DB+runtime dan
  kecepatan disk. Worst-case boot/menu switch sekitar
  **12 menit**; kasus umum (sudah terbaru / install kecil)
  jauh lebih cepat. Selama switch dari menu router mati,
  tunnel dibiarkan hidup.
- Menu `upgrade` me-restart router saja; tunnel dibiarkan hidup.
  Watchdog tunnel-only berjalan di menu utama **dan semua submenu**
  (upgrade/settings/logs/shell, termasuk prompt konfirmasi/pin):
  siklus baca 15 detik mengecek router sehat + cloudflared hidup,
  me-restart tunnel saja maks 5 percobaan beruntun, dan menampilkan
  banner URL baru; di akhir switch/restart router yang sehat ada
  satu percobaan pemulihan segera (berbagi budget 5 yang sama).
  Ini menutup kasus cloudflared OOM-kill saat spike memori
  switch/boot di RAM kecil yang dulu tidak pulih selama user diam
  di submenu. Bila watchdog me-restart tunnel, URL quick tunnel
  bisa berubah.

Update versi **baked** (fallback di image) tetap lewat image baru:

1. Ubah `ARG NINEROUTER_VERSION` / `CLOUDFLARED_VERSION` (+ sha256
   cloudflared per arch) / base Node di `9router/Dockerfile`, dan tag
   versi di `.github/workflows/build.yml`.
2. Push ke `main` — GitHub Actions build multi-arch dan push GHCR.
3. Di panel: ganti/refresh image server, Restart (data tetap).

Server lama yang variabelnya masih `NINEROUTER_VERSION=0.6.3` +
`UPDATE_ON_START=false`: ubah keduanya di tab Startup ke
`latest` + `true` (atau pilih dari menu `upgrade`) agar auto-update
aktif; nilai lama tidak diubah diam-diam.

## Keamanan

- Dashboard terekspos lewat tunnel publik: password kuat wajib,
  gate fail-closed (password lemah = tunnel mati), API wajib key,
  9Router bind `127.0.0.1` saja.
- Secret tidak pernah masuk argv/log/startup command; token tunnel
  diteruskan lewat environment. Install update menjalankan npm
  dengan environment terkunci (`env -i`, hanya PATH+HOME), registry
  resmi npm dikunci, config user/global diabaikan (`curl -q` juga
  mengabaikan `.curlrc`), staging install eksklusif (tanaman
  `.npmrc` di staging lama dihapus terverifikasi, tidak dipakai),
  cache di staging lalu dihapus; password/token/secret tidak
  masuk env npm.
- **Batas kepercayaan npm (penting):** environment terkunci hanya
  melindungi env, bukan filesystem. Kode postinstall dan runtime
  dari paket npm 9router (dan dependensinya) berjalan sebagai
  user container yang sama, sehingga **bisa membaca
  `.9router/` termasuk DB dan `.secrets.env`** (JWT/API-key
  secret/salt) serta API key provider di DB. Auto-latest berarti
  **percaya setiap rilis npm 9router berikutnya secara otomatis**
  tanpa review. Bila itu tidak diterima: pin versi eksak yang
  sudah dipercaya, atau `UPDATE_ON_START=false` + upgrade manual
  dari menu setelah mengecek rilisnya, atau mode baked saja.
- Versi hanya diterima sebagai semver eksak `x.y.z` atau `latest`;
  spec npm lain, path, dan metachar ditolak di egg dan CLI.
  Jalur update menolak symlink dan memverifikasi `package.json`
  versi target sebelum eksekusi.
- Menu `shell` = akses penuh container. Beri akses console hanya ke
  orang yang dipercaya penuh. Jangan bagikan screenshot tab Startup
  (password/token tampil di sana).

## Build lokal

```bash
docker buildx build --platform linux/amd64,linux/arm64 \
  -t ghcr.io/fikmds/9router-yolk:latest ./9router
```

## Lisensi

MIT. 9Router dan cloudflared adalah proyek pemiliknya masing-masing.
