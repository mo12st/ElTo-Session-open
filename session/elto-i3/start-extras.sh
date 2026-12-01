#!/bin/bash
# Started by i3.conf. Compositor (picom v12+ needed by zenith on i3), then zenith if installed.
feh --bg-fill /opt/elto-session/wallpapers/aquarelle-paper.png 2>/dev/null || xsetroot -solid "#356B8C"
pkill -x picom; pkill -f "venv/bin/python main.py"
picom --config /opt/elto-session/elto-i3/picom.conf -b
if [ -x /opt/zenith-shell/venv/bin/python ]; then
  # Zenith writes into its own directory (styles/colors.css), so run an unmodified per-user copy of the pinned source.
  Z="$HOME/.local/share/zenith-shell"
  mkdir -p "$Z" && tar -C /opt/zenith-shell --exclude=./venv -cf - . | tar -C "$Z" --skip-old-files -xf - 2>/dev/null || true
  cd "$Z" && nohup /opt/zenith-shell/venv/bin/python main.py >>"$HOME/.local/state/zenith.log" 2>&1 &
else
  echo "zenith-shell not installed (run install-zenith.sh)" >>"$HOME/.local/state/zenith.log"
fi
