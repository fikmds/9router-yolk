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
| 9Router | 0.6.3 | npm global di image, pin persis |
| cloudflared | 2026.12.2 | binary resmi, sha256 diverifikasi saat build per arch |
| CLI `9router-egg` | — | menu interaktif berwarna, link OSC8 clickable |

Pola yolks Pterodactyl: user `container`, `HOME=/home/container`,
`WORKDIR /home/container`, `STOPSIGNAL SIGINT`, tini PID 1, entrypoint
meng-expand `{{VARIABLE}}` dari `$STARTUP` lalu `exec`.

## Cara pakai (egg)

1. Import `egg/egg-9router.json` di Admin → Eggs → Import Egg.
2. Buat server dari egg **9Router Eggs**. Saran limit: RAM 768 MiB,
   swap 256, disk 1024 MiB, CPU 100%. Allocation bebas (hindari 20128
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
   - Lainnya: `LANGUAGE` id/en, `CLI_COLOR`, `CLI_MODE`,
     `TUNNEL_PROTOCOL`, `ENABLE_REQUEST_LOGS`, `HEAP_MB`.
4. Start. Install script egg hanya menyiapkan folder data persisten —
   tidak ada download aplikasi. Di console muncul banner berwarna,
   link dashboard/API yang bisa dipencet, lalu menu CLI `9router ❯`:
   `1 status · 2 url · 3 settings · 4 restart · 5 restart-tunnel ·
   6 logs · 7 shell · 8 clear · 0 help · stop`.
5. Buka link dashboard, login, buat API key untuk client `/v1`.
   API wajib key (`REQUIRE_API_KEY=true` dipaksa).

Data persisten di `/home/container/.9router/` (DB + secrets).
Reinstall tidak menghapusnya; snapshot DB dibuat sebelum reinstall.

## Update versi

Versi terpin di image. Update = image baru:

1. Ubah `ARG NINEROUTER_VERSION` / `CLOUDFLARED_VERSION` (+ sha256
   cloudflared per arch) / base Node di `9router/Dockerfile`, dan tag
   versi di `.github/workflows/build.yml`.
2. Push ke `main` — GitHub Actions build multi-arch dan push GHCR.
3. Di panel: ganti/refresh image server, Restart (data tetap).

`NINEROUTER_VERSION` dan `UPDATE_ON_START` di Startup settings hanya
penanda kompatibilitas server lama; keduanya tidak mengunduh apa pun
saat runtime.

## Keamanan

- Dashboard terekspos lewat tunnel publik: password kuat wajib,
  gate fail-closed (password lemah = tunnel mati), API wajib key,
  9Router bind `127.0.0.1` saja.
- Secret tidak pernah masuk argv/log/startup command; token tunnel
  diteruskan lewat environment.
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
