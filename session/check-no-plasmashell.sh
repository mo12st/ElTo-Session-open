#!/bin/sh
# Proof that ElTo never starts the Plasma shell, even though plasma-workspace is installed (plasma-integration ->
# xdg-desktop-portal-kde -> plasma-workspace). Exit 0 only when every check passes. Run inside a logged-in ElTo session.
fail=0
ok() { echo "PASS $1"; }
bad() { echo "FAIL $1"; fail=1; }
pgrep -x plasmashell >/dev/null && bad "plasmashell is running" || ok "plasmashell is not running"
pgrep -x plasma_session >/dev/null && bad "plasma_session is running" || ok "plasma_session is not running"
pgrep -x quickshell >/dev/null && ok "quickshell (ElTo panel) is running" || bad "quickshell is not running"
st=$(systemctl --user is-enabled plasma-plasmashell.service 2>&1); [ "$st" = masked ] && ok "plasma-plasmashell.service masked" || bad "plasma-plasmashell.service is '$st'"
ls /usr/share/wayland-sessions/ 2>/dev/null | grep -qi plasma && bad "a Plasma session entry exists" || ok "no Plasma session entry"
# a launcher in /etc/xdg/autostart is fine when the user's Hidden=true override shadows it (elto-session writes those)
f=""
for l in $(grep -il "plasmashell" /etc/xdg/autostart/*.desktop /usr/share/dbus-1/services/*.service 2>/dev/null); do
  n=$(basename "$l")
  if [ -f "$HOME/.config/autostart/$n" ] && grep -q '^Hidden=true' "$HOME/.config/autostart/$n"; then echo "INFO $n present but hidden by user override"; else f="$f $l"; fi
done
[ -z "$f" ] && ok "no autostart or D-Bus service launches plasmashell" || bad "launchers found: $f"
exit $fail
