#!/bin/bash
# Started by i3.conf. Compositor (picom v12+ needed by zenith on i3), then zenith if installed.
xsetroot -solid "#356B8C"
pkill -x picom; pkill -f "zenith-shell/main.py"
picom --config /opt/elto-session/elto-i3/picom.conf -b
if [ -x /opt/zenith-shell/venv/bin/python ]; then
  cd /opt/zenith-shell && nohup /opt/zenith-shell/venv/bin/python main.py >>"$HOME/.local/state/zenith.log" 2>&1 &
else
  echo "zenith-shell not installed (run install-zenith.sh)" >>"$HOME/.local/state/zenith.log"
fi
