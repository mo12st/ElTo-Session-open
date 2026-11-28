#!/bin/bash
# Builds the packages and a local pacman repo (repo-add). Run as a normal user on Arch (makepkg refuses root).
set -euo pipefail
cd "$(dirname "$0")"
makepkg -f --noconfirm --nocheck ${SKIPDEPS:+--nodeps}
mkdir -p repo; cp -f *.pkg.tar.zst repo/
(cd repo && repo-add -n elto.db.tar.gz *.pkg.tar.zst)
ls -la repo
