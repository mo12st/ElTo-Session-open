#!/bin/bash
# Builds the ElTo live ISO from ./pr (iso/build.sh) in an Arch container, boots it in QEMU, takes screenshots. No upload.
set -x
REPO=$PWD
sudo rm -rf /usr/share/dotnet /opt/ghc /usr/local/lib/android /opt/hostedtoolcache/CodeQL
df -h / /mnt | cat
sudo mkdir -p /mnt/work && sudo chmod 777 /mnt/work
docker run --rm --privileged -v "$REPO/pr":/repo -v /mnt/work:/work archlinux:latest bash -c 'cd /repo && OUT=/work/out WORKDIR=/work/w bash iso/build.sh' > /tmp/isobuild.log 2>&1; echo "build rc=$?"
tail -n 60 /tmp/isobuild.log | cut -c1-200
grep -a -E "overlay|^[0-9]+ /tmp|ERROR|error:" /tmp/isobuild.log | head -20
ls -la /mnt/work/out
[ -n "$(ls /mnt/work/out/*.iso 2>/dev/null)" ] || exit 1
sudo chmod 666 /dev/kvm || true
sudo apt-get install -y -qq imagemagick >/dev/null
bash "$REPO/pr/iso/boot-test.sh" /mnt/work/out
