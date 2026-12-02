# Source from session/elto-session after the elto.safe block, before kwin_wayland starts.
# Runs the probe. In "legacy" tier it hands over to the X11 session (elto-i3), which already exists in this repo.
# Opt out: touch ~/.config/elto/no-legacy-mode, or boot arg elto.nolegacy=1. Force: ELTO_TIER_FORCE or elto.legacy=1.
L=${ELTO_ROOT:-/opt/elto-session}/elto-legacy
if [ ! -e "$HOME/.config/elto/no-legacy-mode" ] && ! grep -qw 'elto.nolegacy=1' /proc/cmdline 2>/dev/null && [ -x "$L/elto-hwprobe" ]; then
  grep -qw 'elto.legacy=1' /proc/cmdline 2>/dev/null && export ELTO_TIER_FORCE=legacy
  eval "$("$L/elto-hwprobe" --env)"
  echo "elto hwprobe: tier=$ELTO_TIER $ELTO_REASONS"
  "$L/elto-legacy-apply" "$ELTO_TIER"
  if [ "$ELTO_TIER" = legacy ] && [ -x /usr/local/bin/elto-i3-session ] && [ -z "$ELTO_NO_I3_HANDOVER" ]; then
    # this session is Wayland (no X server yet): start a rootless Xorg on this VT and run i3 inside it
    if [ -z "$DISPLAY" ] && command -v xinit >/dev/null 2>&1; then
      exec xinit /usr/local/bin/elto-i3-session -- /usr/bin/Xorg "vt${XDG_VTNR:-1}" -keeptty -noreset
    fi
    exec /usr/local/bin/elto-i3-session
  fi
fi
