#!/bin/bash
# Local helper: build the packages and an UNSIGNED local repo for a channel on an Arch machine (not root).
# Usage: build-repo.sh [testing|stable]   -> packaging/arch/repo/  (CI uses packaging/scripts/ci-container.sh instead)
set -euo pipefail
cd "$(dirname "$0")"
CH=${1:-testing}
rm -rf pkgs; ELTO_CHANNEL=$CH PKGDEST="$PWD/pkgs" makepkg -sCf --noconfirm --nocheck
../scripts/repo-build.sh "$CH" pkgs repo
