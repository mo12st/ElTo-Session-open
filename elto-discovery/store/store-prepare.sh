#!/bin/bash
# ElTo Discovery catalog preparation. Runs at login from /etc/xdg/autostart.
# Purpose: the Flathub remote and its app metadata exist before the store is
# opened, so a first run does not sit empty or "loading" for minutes.
# Context: elto-discovery/store/README.md and the freeze investigation.
# Best effort, quiet, logged. Never blocks the session; always exits 0.
set -u

STATE="${XDG_STATE_HOME:-$HOME/.local/state}/elto"
LOG="$STATE/store-prepare.log"
STAMP="$STATE/store-appstream.stamp"
mkdir -p "$STATE" 2>/dev/null || exit 0
command -v flatpak >/dev/null 2>&1 || exit 0

if command -v flock >/dev/null 2>&1; then
  exec 9>"$STATE/store-prepare.lock" 2>/dev/null || exit 0
  flock -n 9 || exit 0
fi

log() { printf '%s %s\n' "$(date -Is)" "$*" >>"$LOG" 2>/dev/null; }

# keep the log small: rotate once past 64 KiB
if [ -f "$LOG" ]; then
  sz=$(stat -c %s "$LOG" 2>/dev/null || echo 0)
  [ "$sz" -gt 65536 ] && mv -f "$LOG" "$LOG.1" 2>/dev/null
fi

remote_ok() { flatpak remotes --columns=name 2>/dev/null | grep -qx flathub; }

if ! remote_ok; then
  # at login the network may still be coming up: three tries, 20 s apart
  DELAY="${STORE_PREPARE_RETRY_DELAY:-20}"
  for i in 1 2 3; do
    if flatpak remote-add --if-not-exists --subset=verified_floss flathub \
         https://flathub.org/repo/flathub.flatpakrepo >>"$LOG" 2>&1; then
      log "flathub remote added"
      break
    fi
    log "flathub remote-add failed (attempt $i)"
    [ "$i" -lt 3 ] && [ "$DELAY" -gt 0 ] && sleep "$DELAY"
  done
fi

remote_ok || exit 0

# prefetch app metadata outside the store UI, at most once a day
if [ -f "$STAMP" ] && [ -z "$(find "$STAMP" -mtime +1 2>/dev/null)" ]; then
  exit 0
fi
if flatpak update --appstream >>"$LOG" 2>&1; then
  touch "$STAMP" 2>/dev/null
  log "appstream refreshed"
else
  log "appstream refresh failed"
fi
exit 0
