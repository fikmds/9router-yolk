#!/bin/bash
# Pterodactyl yolk entrypoint: allowlist startup, exec langsung (tanpa eval).
set -u
cd /home/container 2>/dev/null || cd "$HOME" || exit 1
export TZ="${TZ:-UTC}"
case "${STARTUP:-9router-egg}" in
  9router-egg|/usr/local/bin/9router-egg)
    exec /usr/local/bin/9router-egg ;;
  *)
    echo "[9ROUTER] STARTUP tidak diizinkan di yolk ini: hanya 9router-egg" >&2
    exit 1 ;;
esac
