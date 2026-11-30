#!/bin/bash
# Builds Calamares 3.4.3 from the upstream release tarball (GPL-3.0-or-later, codeberg.org/Calamares/calamares) inside the Arch build container.
# Result: $1 (a DESTDIR tree with /usr) that build.sh copies into the live image. No AUR, no third-party binaries.
set -euxo pipefail
DEST=${1:?destdir}
V=3.4.3
SHA=144cbbf6bdcebfb21685950db4f0777218519df095f62f4aa392f28348110d18
W=/tmp/calbuild; rm -rf $W; mkdir -p $W; cd $W
pacman -S --noconfirm --needed cmake ninja extra-cmake-modules qt6-base qt6-declarative qt6-svg qt6-tools qt6-translations \
  kpmcore yaml-cpp libpwquality kcoreaddons ki18n polkit-qt6 python pybind11 boost icu curl
curl -fsSL -o c.tgz https://codeberg.org/Calamares/calamares/releases/download/v$V/calamares-$V.tar.gz
echo "$SHA  c.tgz" | sha256sum -c -
tar xf c.tgz; cd calamares-$V
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_INSTALL_LIBDIR=lib \
  -DWITH_QT6=ON -DWITH_PYBIND11=ON -DBUILD_TESTING=OFF -DWITH_PYTHONQT=OFF -DINSTALL_CONFIG=OFF -DINSTALL_POLKIT=ON \
  -DSKIP_MODULES="webview tracking dracut dracutlukscfg interactiveterminal plasmalnf oemid packagechooser netinstall packages plymouthcfg preservefiles shellprocess contextualprocess"
cmake --build build
DESTDIR=$DEST cmake --install build
find $DEST -type f \( -path "*/bin/*" -o -name "libcalamares*" \) > /tmp/cal.files
head -20 /tmp/cal.files; ls $DEST/usr/lib/calamares/modules | tr "\n" " "; echo
du -sh $DEST
