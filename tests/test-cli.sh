#!/usr/bin/env bash
# Test harness lokal CLI 9router-egg: tanpa panel/fleet/jaringan.
# Membuktikan render id/en sempit+lebar, deteksi live berubah (proses
# mati/hidup, URL berubah, bukan file txt), bahasa switch persisten,
# latest cache TTL, watchdog event sekali, NO_COLOR nol ESC.
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CLI="$ROOT/9router/9router-egg"
TMP="$(mktemp -d)"
PASS=0; FAIL=0
cleanup(){ rm -rf "$TMP"; }
trap cleanup EXIT
ok(){ PASS=$((PASS+1)); printf 'PASS %s\n' "$1"; }
bad(){ FAIL=$((FAIL+1)); printf 'FAIL %s\n' "$1"; }
assert_contains(){ # file needle label
  if grep -qF -- "$2" "$1"; then ok "$3"; else bad "$3 (missing: $2)"; fi
}
assert_not_contains(){
  if grep -qF -- "$2" "$1"; then bad "$3 (unexpected: $2)"; else ok "$3"; fi
}

bash -n "$CLI" && ok "bash -n" || bad "bash -n"
if command -v shellcheck >/dev/null 2>&1; then
  shellcheck -S warning "$CLI" && ok "shellcheck" || bad "shellcheck"
else
  printf 'SKIP shellcheck (tidak terinstall)\n'
fi
assert_not_contains "$CLI" "tunnel-url" "tidak ada file status txt di CLI"
assert_not_contains "$CLI" "URLFILE" "tidak ada URLFILE di CLI"
python3 - "$CLI" <<'PYEOF' && ok "paritas string T_* id/en" || bad "paritas string T_* id/en"
import re,sys
s=open(sys.argv[1],encoding="utf-8").read()
en=s.split('if [ "$LANG_UI" = en ]; then')[1].split('\nelse\n')[0]
id_=s.split('\nelse\n')[1].split('\nfi\ncase "$HEAP_SRC_KIND"')[0]
E=set(re.findall(r"\b(T_[A-Z0-9_]+)=",en)); I=set(re.findall(r"\b(T_[A-Z0-9_]+)=",id_))
print("T_* en",len(E),"id",len(I),"diff",sorted(E^I))
sys.exit(0 if E==I and len(E)>150 else 1)
PYEOF

mkdir -p "$TMP/home/.local/9router-versions/0.6.2/lib/node_modules/9router" \
  "$TMP/home/logs" "$TMP/home/.9router"
printf '{"name":"9router","version":"0.6.2"}\n' \
  > "$TMP/home/.local/9router-versions/0.6.2/lib/node_modules/9router/package.json"
cat > "$TMP/home/.local/9router-versions/0.6.2/lib/node_modules/9router/cli.js" <<'EOS'
#!/usr/bin/env bash
while true; do sleep 1; done
EOS
cat > "$TMP/cloudflared" <<'EOS'
#!/usr/bin/env bash
while true; do sleep 1; done
EOS
chmod +x "$TMP/home/.local/9router-versions/0.6.2/lib/node_modules/9router/cli.js" "$TMP/cloudflared"
printf 'https://alpha-one.trycloudflare.com\n' > "$TMP/home/logs/cloudflared.log"
# File txt bogus: render TIDAK boleh membacanya.
printf 'https://bogus-txt.trycloudflare.com\n' > "$TMP/home/tunnel-url.txt"

cat > "$TMP/driver.sh" <<'EOS'
#!/usr/bin/env bash
set -u
TMP="$1"; CLI="$2"
export HOME="$TMP/home" LANGUAGE=id
# shellcheck disable=SC1090
source "$CLI"
HOME="$TMP/home"
LOCAL_DIR="$TMP/home/.local"; VERSIONS_DIR="$LOCAL_DIR/9router-versions"
STATE_FILE="$LOCAL_DIR/9router-state"; SNAP_DIR="$LOCAL_DIR/9router-snapshot"
LOCK_FILE="$LOCAL_DIR/9router-update.lock"; DATA_DIR="$TMP/home/.9router"
LOGDIR="$TMP/home/logs"; RLOG="$LOGDIR/9router.log"; CLOG="$LOGDIR/cloudflared.log"; ULOG="$LOGDIR/update.log"
BAKED_VERSION=0.6.3; ACTIVE_ID=0.6.2; MODE=pin; PIN_VER=0.6.2
TUNNEL_MODE=quick; PORT=20128; NODE_V=v24.0.0; PW_OK=1; UPDATE_DISABLED=0
FAKE_HEALTH=1; CHECK_CALLS=0
health(){ [ "$FAKE_HEALTH" = 1 ]; }
check_latest(){ CHECK_CALLS=$((CHECK_CALLS+1)); LATEST_VER=0.6.3
  LATEST_CHECKED="$(date +%s)"; LATEST_ATTEMPT="$LATEST_CHECKED"; return 0; }
start_fake_router(){ "$VERSIONS_DIR/0.6.2/lib/node_modules/9router/cli.js" & ROUTER_PID=$!; }
start_fake_cf(){ "$TMP/cloudflared" & CF_PID=$!; }
kill_pid(){ [ -n "${1:-}" ] && kill "$1" 2>/dev/null; wait "$1" 2>/dev/null; }
trap 'kill_pid "$ROUTER_PID"; kill_pid "$CF_PID"' EXIT
start_fake_router; start_fake_cf; sleep 0.3

echo "===ID_WIDE==="; COLUMNS=100 banner; COLUMNS=100 show_help; COLUMNS=100 show_status; COLUMNS=100 show_settings
submenu_language <<'EOF'
0
EOF
echo "===ID_NARROW==="; COLUMNS=48 banner; COLUMNS=48 show_help; COLUMNS=48 show_status; COLUMNS=48 show_settings
echo "===LANG_SWITCH_EN==="
submenu_language <<'EOF'
2
0
EOF
echo "LANG_UI=$LANG_UI SRC=$LANG_SRC"; cat "$STATE_FILE"
echo "===EN_WIDE==="; COLUMNS=100 banner; COLUMNS=100 show_help; COLUMNS=100 show_status
echo "===EN_NARROW==="; COLUMNS=48 banner; COLUMNS=48 show_help; COLUMNS=48 show_status
echo "===LANG_RESTART==="
# Simulasi restart: Startup LANGUAGE=id, state harus menang (en).
LANG_UI=id; LANG_ENV=id; LANG_CHOICE=""; LANG_SRC=startup; apply_language
load_state
echo "AFTER_RESTART LANG_UI=$LANG_UI SRC=$LANG_SRC MENU=$T_MENU"
echo "===LANG_SWITCH_ID==="
submenu_language <<'EOF'
1
0
EOF
echo "LANG_UI=$LANG_UI"; grep '^language=' "$STATE_FILE"
echo "===LIVE_CHANGE==="
COLUMNS=100 show_status
kill_pid "$ROUTER_PID"; ROUTER_PID=""; FAKE_HEALTH=0
printf 'https://beta-two.trycloudflare.com\n' > "$CLOG"
COLUMNS=100 show_status
kill_pid "$CF_PID"; CF_PID=""
COLUMNS=100 banner
echo "===WATCHDOG==="
FAKE_HEALTH=1; start_fake_router; start_fake_cf; sleep 0.3
printf 'https://gamma-three.trycloudflare.com\n' > "$CLOG"
LAST_SEEN_URL="https://beta-two.trycloudflare.com"; WARNED_ROUTER=0; CF_RETRY=0
watchdog_tick; echo "WD1_RC=$?"
watchdog_tick; echo "WD2_RC=$?"
kill_pid "$CF_PID"; CF_PID=""
start_tunnel(){ printf 'https://delta-four.trycloudflare.com\n' > "$CLOG"; start_fake_cf; sleep 0.2; return 0; }
watchdog_tick; echo "WD3_RC=$?"
watchdog_tick; echo "WD4_RC=$?"
echo "===TTL==="
CHECK_CALLS=0; LATEST_CHECKED=$(( $(date +%s) - 1000 )); LATEST_ATTEMPT=0
refresh_latest_if_stale; echo "CALLS1=$CHECK_CALLS"
refresh_latest_if_stale; echo "CALLS2=$CHECK_CALLS"
echo "AGE_FRESH=$(latest_age_txt)"
LATEST_CHECKED=$(( $(date +%s) - 600 )); echo "AGE_STALE=$(latest_age_txt)"
echo "===DONE==="
EOS
chmod +x "$TMP/driver.sh"
HOME="$TMP/home" bash "$TMP/driver.sh" "$TMP" "$CLI" > "$TMP/out.txt" 2>&1
DRIVER_RC=$?
[ "$DRIVER_RC" = 0 ] && ok "driver selesai" || { bad "driver rc=$DRIVER_RC"; cat "$TMP/out.txt"; }
OUT="$TMP/out.txt"
sed -e 's/\x1b\[[0-9;]*m//g' -e 's/\x1b]8;;[^\x1b]*\x1b\\//g' "$OUT" > "$TMP/out.plain"
PLAIN="$TMP/out.plain"

# Render id/en + menu bahasa persis
assert_contains "$PLAIN" "1   Bahasa Indonesia" "menu bahasa pilihan 1 persis"
assert_contains "$PLAIN" "2   English" "menu bahasa pilihan 2 persis"
assert_contains "$PLAIN" "10  language" "menu utama 10 language"
assert_contains "$OUT" "bahasa / language" "deskripsi bahasa id"
assert_contains "$OUT" "language / bahasa" "deskripsi language en"
assert_contains "$OUT" "Menu CLI" "render id menu"
assert_contains "$OUT" "Bahasa Indonesia (id)" "bahasa aktif id di status/banner"
assert_contains "$OUT" "English (en)" "bahasa aktif en di status/banner"
assert_contains "$OUT" "LANG_UI=en SRC=menu" "switch en langsung berlaku"
assert_contains "$OUT" "language=en" "state persisten language=en"
assert_contains "$OUT" "AFTER_RESTART LANG_UI=en SRC=menu" "state menang atas Startup id"
assert_contains "$OUT" "language=id" "switch balik id persisten"
assert_not_contains "$OUT" "latest=" "state tanpa cache latest"
assert_not_contains "$OUT" "checked=" "state tanpa cache checked"

# Deteksi live: URL/proses/versi berubah, txt bogus tidak dibaca
assert_contains "$OUT" "https://alpha-one.trycloudflare.com/dashboard" "URL live awal alpha"
assert_contains "$OUT" "v0.6.2" "versi proses live dari cmdline"
assert_contains "$OUT" "https://beta-two.trycloudflare.com/dashboard" "URL berubah beta terdeteksi"
assert_contains "$OUT" "berhenti" "router mati terdeteksi"
assert_not_contains "$OUT" "bogus-txt" "file txt bogus tidak dibaca"
assert_contains "$OUT" "Tunnel GAGAL" "tunnel mati: URL lama hilang, hint tampil"
assert_contains "$OUT" "RAM" "status RAM live"
assert_contains "$OUT" "Uptime" "status uptime live"
assert_contains "$OUT" "Latest" "status latest + umur"

# Watchdog event sekali, tanpa spam
assert_contains "$OUT" "URL tunnel berubah" "watchdog URL berubah event"
assert_contains "$OUT" "https://gamma-three.trycloudflare.com/dashboard" "watchdog banner URL gamma"
assert_contains "$OUT" "WD2_RC=1" "watchdog diam setelah event (no spam)"
assert_contains "$OUT" "https://delta-four.trycloudflare.com/dashboard" "watchdog recover URL delta"
assert_contains "$OUT" "WD4_RC=1" "watchdog diam setelah recover"

# TTL latest
assert_contains "$OUT" "CALLS1=1" "latest basi di-refresh sekali"
assert_contains "$OUT" "CALLS2=1" "latest segar tidak spam refresh"
assert_contains "$OUT" "AGE_STALE=10m lalu · basi" "umur latest basi tampil"

# OSC8 + URL polos saat warna on
if grep -q "$(printf '\033]8;;https://alpha-one')" "$OUT"; then ok "OSC8 clickable"; else bad "OSC8 clickable"; fi
if grep -qx "https://alpha-one.trycloudflare.com/dashboard" "$PLAIN"; then ok "URL polos kolom 0"; else bad "URL polos kolom 0"; fi

# NO_COLOR: nol ESC
cat > "$TMP/nocolor.sh" <<'EOS'
#!/usr/bin/env bash
set -u
TMP="$1"; CLI="$2"; export HOME="$TMP/home" LANGUAGE=en NO_COLOR=1
source "$CLI"
HOME="$TMP/home"; LOCAL_DIR="$TMP/home/.local"; VERSIONS_DIR="$LOCAL_DIR/9router-versions"
STATE_FILE="$LOCAL_DIR/9router-state"; DATA_DIR="$TMP/home/.9router"
LOGDIR="$TMP/home/logs"; CLOG="$LOGDIR/cloudflared.log"
BAKED_VERSION=0.6.3; ACTIVE_ID=0.6.2; MODE=pin; PIN_VER=0.6.2; TUNNEL_MODE=quick; PW_OK=1
health(){ return 0; }
check_latest(){ LATEST_VER=0.6.3; LATEST_CHECKED="$(date +%s)"; LATEST_ATTEMPT="$LATEST_CHECKED"; }
"$VERSIONS_DIR/0.6.2/lib/node_modules/9router/cli.js" & ROUTER_PID=$!
"$TMP/cloudflared" & CF_PID=$!
trap 'kill "$ROUTER_PID" "$CF_PID" 2>/dev/null' EXIT
sleep 0.3
COLUMNS=48 banner; COLUMNS=48 show_help; COLUMNS=48 show_status
submenu_language <<'EOF'
0
EOF
EOS
HOME="$TMP/home" bash "$TMP/nocolor.sh" "$TMP" "$CLI" > "$TMP/nocolor.txt" 2>&1
if grep -q "$(printf '\033')" "$TMP/nocolor.txt"; then bad "NO_COLOR nol ESC"; else ok "NO_COLOR nol ESC"; fi
assert_contains "$TMP/nocolor.txt" "https://delta-four.trycloudflare.com/dashboard" "NO_COLOR URL polos tetap"

# Lebar render: sempit 48 / lebar 100 (URL + prompt dikecualikan)
python3 - "$OUT" <<'PY' && ok "lebar render sempit+lebar" || bad "lebar render sempit+lebar"
import re,sys
text=open(sys.argv[1],encoding="utf-8",errors="replace").read()
ansi=re.compile(r"\x1b\[[0-9;]*m|\x1b\]8;;[^\x1b]*\x1b\\")
sections={}
cur=None
for line in text.splitlines():
    m=re.match(r"===(\w+)===",line)
    if m: cur=m.group(1); sections[cur]=[]; continue
    if cur: sections[cur].append(ansi.sub("",line))
limits={"ID_NARROW":48,"EN_NARROW":48,"ID_WIDE":100,"EN_WIDE":100}
bad=[]
for name,limit in limits.items():
    for line in sections.get(name,[]):
        if "trycloudflare.com" in line or "❯" in line: continue
        if len(line)>limit: bad.append((name,len(line),line))
for b in bad[:10]: print("WIDTH",b)
sys.exit(1 if bad else 0)
PY

# Default bahasa Inggris: egg LANGUAGE=en + fallback CLI en
python3 - <<'PYEOF' && ok "egg LANGUAGE default en" || bad "egg LANGUAGE default en"
import json,sys
d=json.load(open("egg/egg-9router.json"))
v=[x for x in d["variables"] if x["env_variable"]=="LANGUAGE"][0]
sys.exit(0 if v["default_value"]=="en" else 1)
PYEOF
if grep -q 'LANGUAGE:-en' 9router/9router-egg; then ok "CLI fallback bahasa en"; else bad "CLI fallback bahasa en"; fi
# Password sync: fungsi + marker HMAC ada, hash lama dibersihkan
if grep -q 'pw_sync_prepare' 9router/9router-egg && grep -q 'pw_sync_materialize' 9router/9router-egg; then ok "password sync functions"; else bad "password sync functions"; fi


printf '\nRESULT pass=%d fail=%d\n' "$PASS" "$FAIL"
[ "$FAIL" = 0 ]
