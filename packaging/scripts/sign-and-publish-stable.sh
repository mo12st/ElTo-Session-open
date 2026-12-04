#!/bin/bash
# RUN ON THE MAINTAINER'S OWN MACHINE. The stable signing key never leaves it and is never given to GitHub.
# Usage: sign-and-publish-stable.sh ARTIFACT_DIR REPO_CHECKOUT KEYID
#   ARTIFACT_DIR  unpacked output of the "pkg-stable-build" workflow (unsigned packages + SHA256SUMS)
#   REPO_CHECKOUT local clone of the elto-repo repository (GitHub Pages), branch gh-pages or main
# It verifies the checksums, signs every package, rebuilds+signs the stable db and COMMITS in the repo checkout.
# Pushing is a separate, deliberate step: it prints the command, it does not run it.
set -euo pipefail
A=${1:?artifact dir}; REPO=${2:?elto-repo checkout}; KEY=${3:?gpg key id}
here=$(cd "$(dirname "$0")" && pwd)
(cd "$A" && sha256sum -c SHA256SUMS) || { echo "checksum mismatch: do not sign" >&2; exit 1; }
gpg --list-secret-keys "$KEY" >/dev/null
echo "Signing with: $(gpg --list-secret-keys --with-colons "$KEY" | awk -F: '/^fpr/{print $10; exit}')"
read -r -p "Type the fingerprint tail (last 8) to confirm: " ans
[ "$ans" = "$(gpg --list-secret-keys --with-colons "$KEY" | awk -F: '/^fpr/{print substr($10,length($10)-7); exit}')" ] || { echo "aborted"; exit 1; }
mkdir -p "$REPO/stable"
ELTO_SIGN_KEY=$KEY "$here/repo-build.sh" stable "$A" "$REPO/stable"
for p in "$REPO"/stable/x86_64/*.pkg.tar.zst; do gpg --verify "$p.sig" "$p" 2>&1 | grep -q 'Good signature' || { echo "bad signature on $p" >&2; exit 1; }; done
(cd "$REPO" && git add -A stable && git commit -m "stable: $(basename "$(ls "$A"/elto-session-*.pkg.tar.zst | head -1)")")
echo "Committed. Review, then publish with:  cd $REPO && git push"
