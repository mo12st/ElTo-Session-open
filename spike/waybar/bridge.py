#!/usr/bin/env python3
"""SPIKE - Waybar window buttons on KWin, without patching KWin or Waybar.

KWin exposes org_kde_plasma_window_management but not zwlr_foreign_toplevel_manager_v1,
so Waybar's wlr/taskbar module sees nothing. This bridge reads elto-windowlist (JSON
lines over the KDE protocol) and turns each window into a Waybar `custom` module:

  /tmp/wbstate/wN.json   {"text": "...", "class": "active", "tooltip": "..."}   (polled by Waybar)
  /tmp/wb-taskbar.json   Waybar config, rewritten only when the window SET changes,
                         then Waybar is sent SIGUSR2 (reload).

Clicking a button runs wbactivate.sh with the window uuid.
Known limits of this shape: a reload on every open/close, one config file rewrite,
and no drag-reorder. See DOCK-VARIANTS / the waybar spec.
"""
import json, os, signal, subprocess, sys, time

STATE = "/tmp/wbstate"
BASE = os.environ.get("WB_BASE", "/tmp/wb-status.json")
OUT = os.environ.get("WB_OUT", "/tmp/wb-taskbar.json")
HELPER = os.environ.get("ELTO_WINDOWLIST", "elto-windowlist")

order = []            # uuids in creation order
wins = {}             # uuid -> {"title","appid","active"}
slots = {}            # uuid -> slot index
written = {}          # slot -> last json text

def log(*a):
    print("BRIDGE", *a, flush=True)

def write_slot(u):
    i = slots[u]
    w = wins[u]
    text = (w["title"] or w["appid"] or "window")[:28]
    obj = {"text": text, "class": "active" if w["active"] else "idle", "tooltip": (w["title"] + "\n" + w["appid"]).strip()}
    s = json.dumps(obj)
    if written.get(i) != s:
        with open(f"{STATE}/w{i}.json", "w") as f:
            f.write(s)
        written[i] = s

def write_config():
    with open(BASE) as f:
        # the shipped config carries // comments, which json does not accept
        cfg = json.loads("\n".join(l for l in f if not l.lstrip().startswith("//")))
    mods = [f"custom/w{slots[u]}" for u in order if u in slots]
    cfg["modules-left"] = mods
    for u in order:
        if u not in slots:
            continue
        cfg[f"custom/w{slots[u]}"] = {
            "exec": f"cat {STATE}/w{slots[u]}.json",
            "interval": 1,
            "return-type": "json",
            "tooltip": True,
            "on-click": f"/tmp/wbactivate.sh {u}",
        }
    tmp = OUT + ".tmp"
    with open(tmp, "w") as f:
        json.dump(cfg, f, indent=2)
    os.replace(tmp, OUT)
    subprocess.run(["pkill", "-USR2", "-x", "waybar"], check=False)
    log("config written, modules:", mods)

def handle(line):
    try:
        m = json.loads(line)
    except Exception:
        return
    ev, u = m.get("event"), m.get("uuid")
    if not u:
        return
    if ev == "add":
        if u not in wins:
            wins[u] = {"title": "", "appid": "", "active": False}
            order.append(u)
            slots[u] = len(slots)
            write_slot(u)
            write_config()
    elif u not in wins:
        return
    elif ev == "close":
        wins.pop(u, None)
        order.remove(u)
        try:
            os.unlink(f"{STATE}/w{slots[u]}.json")
        except FileNotFoundError:
            pass
        written.pop(slots[u], None)
        slots.pop(u, None)
        write_config()
    elif ev == "title":
        wins[u]["title"] = m.get("title", "")
        write_slot(u)
    elif ev == "appid":
        wins[u]["appid"] = m.get("appid", "")
        write_slot(u)
    elif ev == "state":
        flags = m.get("flags", 0)
        wins[u]["active"] = bool(flags & 1)
        write_slot(u)

def main():
    os.makedirs(STATE, exist_ok=True)
    log("start", BASE, "->", OUT)
    p = subprocess.Popen([HELPER], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, bufsize=1)
    log("helper pid", p.pid)
    for line in p.stdout:
        handle(line.strip())

if __name__ == "__main__":
    main()
