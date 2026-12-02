#!/bin/bash
# Build a pacman repository directory for one channel from built packages.
# Usage: repo-build.sh CHANNEL PKGDIR OUTDIR        CHANNEL = stable | testing
# Repo db name must equal the pacman.conf section name: stable -> "elto", testing -> "elto-testing".
# Signing (testing CI or the maintainer's machine only): export ELTO_SIGN_KEY=<keyid> and have that key in gpg.
# Without ELTO_SIGN_KEY the repo is built UNSIGNED (what the stable CI job hands to the maintainer to sign locally).
# Older package versions already present in OUTDIR are kept so users can downgrade with pacman -U / the repo archive.
set -euo pipefail
CH=${1:?channel}; PK=${2:?pkg dir}; OUT=${3:?out dir}
case "$CH" in stable) DB=elto;; testing) DB=elto-testing;; *) echo "channel must be stable|testing" >&2; exit 2;; esac
mkdir -p "$OUT/x86_64"; cp -f "$PK"/*.pkg.tar.zst "$OUT/x86_64/"
cd "$OUT/x86_64"
if [ -n "${ELTO_SIGN_KEY:-}" ]; then
  for p in *.pkg.tar.zst; do [ -f "$p.sig" ] || gpg --batch --yes --detach-sign --no-armor -u "$ELTO_SIGN_KEY" "$p"; done
  repo-add --sign --key "$ELTO_SIGN_KEY" "$DB.db.tar.zst" ./*.pkg.tar.zst
else
  repo-add "$DB.db.tar.zst" ./*.pkg.tar.zst
fi
# GitHub Pages cannot serve symlinks reliably: replace the repo-add symlinks with real copies
for f in "$DB.db" "$DB.files" "$DB.db.sig" "$DB.files.sig"; do [ -L "$f" ] && { t=$(readlink -f "$f"); rm "$f"; cp "$t" "$f"; }; done
sha256sum ./*.pkg.tar.zst "$DB".db.tar.zst > SHA256SUMS
ls -l
