#!/bin/bash
# Lifecycle test in a THROWAWAY Arch container, as root. Usage: install-test.sh DIR_WITH_PKGS [OLDER_DIR]
# DIR has elto-session, elto and elto-plymouth *.pkg.tar.zst; OLDER_DIR (optional) has an earlier build of the same
# packages for upgrade/downgrade tests. Every step prints PASS/FAIL; exit 1 on the first failure.
set -u
NEW=${1:?pkg dir}; OLD=${2:-}
pass() { echo "PASS $1"; }
die()  { echo "FAIL $1"; exit 1; }
chk()  { if eval "$2"; then pass "$1"; else die "$1 [$2]"; fi; }
pk()   { ls "$1"/$2-[0-9]*.pkg.tar.zst | head -1; }
id_sum() { sha256sum /usr/lib/os-release /etc/hostname /etc/issue 2>/dev/null | sha256sum; }
useradd -m tester 2>/dev/null || true
mkdir -p /home/tester/.config /home/tester/.local/state; echo keep > /home/tester/.config/elto-user-file
pacman -Sy --noconfirm >/dev/null
ID0=$(id_sum)
# 1. clean install (optional deps absent)
FIRST=$NEW; [ -n "$OLD" ] && FIRST=$OLD
# 1a. the session alone: no settings modules, no heavy plasma-desktop stack
pacman -U --noconfirm "$(pk "$FIRST" elto-session)" "$(pk "$FIRST" elto-plymouth)" > /tmp/install1a.log 2>&1 || { tail -30 /tmp/install1a.log; die "pacman -U elto-session alone"; }
pass "pacman -U elto-session alone (first version: $(pacman -Q elto-session))"
chk "session alone does not pull plasma-desktop, baloo, powerdevil, firefox" "! pacman -Q plasma-desktop baloo powerdevil firefox >/dev/null 2>&1"
echo "INFO session-alone dependency footprint: $(pacman -Q | wc -l) packages, $(pacman -Qi | awk -F: '/^Installed Size/{v=$2; if (v ~ /GiB/) {gsub(/[^0-9.]/,"",v); t+=v*1024} else if (v ~ /MiB/) {gsub(/[^0-9.]/,"",v); t+=v} else if (v ~ /KiB/) {gsub(/[^0-9.]/,"",v); t+=v/1024}} END{printf "%.0f MiB", t}') installed (includes the base image)"
echo "INFO plasma-workspace present: $(pacman -Q plasma-workspace 2>/dev/null || echo no); required by: $(pacman -Qi plasma-workspace 2>/dev/null | sed -n 's/^Required By *: *//p')"
echo "INFO plasma-integration depends on: $(pacman -Qi plasma-integration 2>/dev/null | sed -n 's/^Depends On *: *//p' | tr -s ' ' | cut -c1-400)"
# 1b. the full meta (settings modules, default apps without Firefox)
pacman -U --noconfirm "$(pk "$FIRST" elto-session)" "$(pk "$FIRST" elto-settings)" "$(pk "$FIRST" elto)" "$(pk "$FIRST" elto-plymouth)" > /tmp/install1.log 2>&1 || { tail -30 /tmp/install1.log; die "pacman -U meta install"; }
pass "pacman -U elto + elto-settings"
chk "settings modules arrive with elto-settings" "pacman -Q plasma-desktop systemsettings >/dev/null 2>&1"
chk "firefox stays optional" "! pacman -Q firefox >/dev/null 2>&1"
chk "kcmshell6 is available" "command -v kcmshell6 >/dev/null"
chk "pacman -Qk reports no missing files" "[ \$(pacman -Qk elto-session elto-plymouth | grep -c ' 0 missing files') = 2 ]"
chk "session entry registered" "[ -f /usr/share/wayland-sessions/elto.desktop ] && [ -x \"\$(sed -n 's/^Exec=//p' /usr/share/wayland-sessions/elto.desktop | awk '{print \$1}')\" ]"
chk "no setuid file owned by elto-session" "[ -z \"\$(pacman -Ql elto-session | awk '{print \$2}' | xargs -I{} find {} -maxdepth 0 -type f -perm /4000 2>/dev/null)\" ]"
chk "host identity untouched" "[ \"\$(id_sum)\" = \"$ID0\" ]"
echo "INFO polkit-agent-helper-1 mode on this image: $(stat -c '%a %U' /usr/lib/polkit-1/polkit-agent-helper-1 2>/dev/null || echo absent)"
chk "optional deps not forced (snapper absent)" "! pacman -Q snapper >/dev/null 2>&1"
V1=$(pacman -Q elto-session)
# 2. user edit of a backup file survives upgrade
echo '# local edit' >> /etc/xdg/kdeglobals
if [ -n "$OLD" ]; then
  pacman -U --noconfirm "$(pk "$NEW" elto-session)" "$(pk "$NEW" elto-settings)" "$(pk "$NEW" elto)" "$(pk "$NEW" elto-plymouth)" > /tmp/upgrade.log 2>&1 || { tail -30 /tmp/upgrade.log; die "upgrade install"; }
  chk "upgrade changed version ($V1 -> $(pacman -Q elto-session))" "[ \"\$(pacman -Q elto-session)\" != \"$V1\" ]"
  chk "local edit kept through upgrade" "grep -q '# local edit' /etc/xdg/kdeglobals"
  pacman -U --noconfirm "$(pk "$OLD" elto-session)" "$(pk "$OLD" elto-settings)" "$(pk "$OLD" elto)" "$(pk "$OLD" elto-plymouth)" > /tmp/downgrade.log 2>&1 || { tail -30 /tmp/downgrade.log; die "downgrade"; }
  chk "downgrade via pacman -U works ($(pacman -Q elto-session))" "pacman -Qk elto-session | grep -q ' 0 missing files'"
  pacman -U --noconfirm "$(pk "$NEW" elto-session)" "$(pk "$NEW" elto-settings)" "$(pk "$NEW" elto)" "$(pk "$NEW" elto-plymouth)" > /tmp/upgrade2.log 2>&1 || die "re-upgrade"
fi
# 3. failed upgrades leave the installed system intact (pacman cannot validate an unsigned local file: it
#    only rejects what is not a package at all; signed repos add signature checks, see docs/packaging/SIGNING.md)
head -c 4096 /dev/urandom > /tmp/garbage-elto-session-1-1-x86_64.pkg.tar.zst
pacman -U --noconfirm /tmp/garbage-elto-session-1-1-x86_64.pkg.tar.zst >/tmp/garbage.log 2>&1 && die "garbage file must be rejected" || pass "non-package file rejected by pacman -U"
pacman -U --noconfirm /nonexistent/elto-session-9-1-x86_64.pkg.tar.zst >/tmp/missing.log 2>&1 && die "missing file must fail" || pass "missing package file fails cleanly"
chk "install intact after failed upgrades" "pacman -Qk elto-session | grep -q ' 0 missing files' && [ -f /usr/share/wayland-sessions/elto.desktop ]"
# 4. removal
pacman -R --noconfirm elto elto-settings elto-plymouth elto-session > /tmp/remove.log 2>&1 || { tail -20 /tmp/remove.log; die "pacman -R"; }
chk "session files removed" "[ ! -e /usr/share/wayland-sessions/elto.desktop ] && [ ! -e /opt/elto-session ] && [ ! -e /usr/bin/elto-session ]"
chk "edited config kept as .pacsave" "[ -f /etc/xdg/kdeglobals.pacsave ] && grep -q '# local edit' /etc/xdg/kdeglobals.pacsave"
chk "user data untouched" "[ \"\$(cat /home/tester/.config/elto-user-file)\" = keep ]"
chk "host identity still untouched" "[ \"\$(id_sum)\" = \"$ID0\" ]"
echo "ALL INSTALL TESTS PASSED"
