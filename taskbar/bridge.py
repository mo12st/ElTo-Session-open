#!/usr/bin/env python3
"""Window bridge for Waybar on KWin (L2 VM verified only).
KWin has no foreign-toplevel protocol, so Waybar's own taskbar sees nothing. This reads the one elto-windowlist helper
(JSON lines, KDE window-management protocol) and:
  - renders one `custom/wN` button per window (max 12, the rest collapse into one "+N" button),
  - rewrites the Waybar config only when the window SET changes, at most once per 300 ms, then SIGUSR2,
  - takes button clicks through a FIFO (no helper process per click),
  - hides Waybar while a window is fullscreen (SIGUSR1 toggles, so state is tracked here and only sent on change).
State lives in $XDG_RUNTIME_DIR/elto-waybar (mode 0700). Window buttons can be switched off (waybarWindowButtons=false);
fullscreen hiding then still works."""
import html, json, os, selectors, signal, subprocess, sys, time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import waybar_gen as G

DEBOUNCE = 0.3
FULLSCREEN_BIT = 8
ACTIVE_BIT = 1


def log(*a):
    print("BRIDGE", *a, flush=True)


def skip(w):
    # the first-run Welcome tour is not a taskbar window
    return w["title"].startswith("Welcome to ElTo") or "elto-welcome" in w["appid"]


class Bridge:
    def __init__(self, theme, helper):
        self.theme = theme
        self.opt = G.options(theme)
        self.rt = G.runtime_dir()
        self.order, self.wins = [], {}
        self.written, self.slots_shown = {}, []
        self.dirty, self.last_write, self.hidden = False, 0.0, False
        self.helper = subprocess.Popen([helper], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, bufsize=1)
        self.fifo = os.path.join(self.rt, "cmd")
        if not os.path.exists(self.fifo):
            os.mkfifo(self.fifo, 0o600)
        self.fifo_fd = os.open(self.fifo, os.O_RDWR | os.O_NONBLOCK)
        self.buf = b""

    # ---- rendering
    def visible(self):
        return [u for u in self.order if u in self.wins and not skip(self.wins[u])]

    def label(self, w):
        t = (w["title"] or w["appid"] or "window").strip() or "window"
        n = 3 if self.opt["position"] in ("left", "right") else 28
        return html.escape(t[:n], quote=False)

    def write_json(self, name, obj):
        s = json.dumps(obj)
        if self.written.get(name) != s:
            tmp = os.path.join(self.rt, name + ".tmp")
            with open(tmp, "w") as f:
                f.write(s)
            os.replace(tmp, os.path.join(self.rt, name))
            self.written[name] = s

    def render_slots(self):
        vis = self.visible()
        shown, rest = vis[:G.MAX_BUTTONS], vis[G.MAX_BUTTONS:]
        for i, u in enumerate(shown):
            w = self.wins[u]
            tip = html.escape((w["title"] + "\n" + w["appid"]).strip(), quote=False)
            self.write_json("w%d.json" % i, {"text": self.label(w), "class": ["wbtn", "active"] if w["active"] else ["wbtn"], "tooltip": tip})
        if rest:
            self.write_json("more.json", {"text": "+%d" % len(rest), "class": ["wbtn"], "tooltip": html.escape("\n".join(self.wins[u]["title"] for u in rest), quote=False)})
        return shown, len(rest)

    def write_config(self):
        shown, more = self.render_slots()
        key = (tuple(shown), more)
        if key == getattr(self, "_key", None):
            return
        self._key = key
        if self.opt["windowButtons"]:
            G.write_files(self.theme, [(i, u) for i, u in enumerate(shown)], more)
            self.signal("SIGUSR2")
            log("config written, buttons:", len(shown), "more:", more)

    def signal(self, name):
        subprocess.run(["pkill", "-" + name[3:], "-u", str(os.getuid()), "-x", "waybar"], check=False)

    # ---- events
    def handle(self, line):
        try:
            m = json.loads(line)
        except Exception:
            return
        ev, u = m.get("event"), m.get("uuid")
        if not u:
            return
        if ev == "add" and u not in self.wins:
            self.wins[u] = {"title": "", "appid": "", "active": False, "fs": False}
            self.order.append(u)
            self.dirty = True
        elif u not in self.wins:
            return
        elif ev == "close":
            self.wins.pop(u)
            self.order.remove(u)
            self.dirty = True
        elif ev == "title":
            self.wins[u]["title"] = m.get("title", "")
            self.dirty = True
        elif ev == "appid":
            self.wins[u]["appid"] = m.get("appid", "")
            self.dirty = True
        elif ev == "state":
            f = m.get("flags", 0)
            self.wins[u]["active"] = bool(f & ACTIVE_BIT)
            self.wins[u]["fs"] = bool(f & FULLSCREEN_BIT)
            self.dirty = True
        self.update_fullscreen()

    def update_fullscreen(self):
        if not self.opt["hideFullscreen"]:
            return
        want = any(w["fs"] for w in self.wins.values())
        if want != self.hidden:
            self.hidden = want
            self.signal("SIGUSR1")
            log("fullscreen", "hide" if want else "show")

    def on_cmd(self, data):
        self.buf += data
        while b"\n" in self.buf:
            line, self.buf = self.buf.split(b"\n", 1)
            parts = line.decode(errors="ignore").split()
            if len(parts) == 2 and parts[0] == "activate" and parts[1] in self.wins:
                self.helper.stdin.write("activate %s\n" % parts[1])
                self.helper.stdin.flush()

    def run(self):
        sel = selectors.DefaultSelector()
        os.set_blocking(self.helper.stdout.fileno(), False)
        sel.register(self.helper.stdout, selectors.EVENT_READ, "helper")
        sel.register(self.fifo_fd, selectors.EVENT_READ, "cmd")
        hbuf = ""
        log("start", "position", self.opt["position"], "buttons", self.opt["windowButtons"])
        while self.helper.poll() is None:
            timeout = max(0.0, DEBOUNCE - (time.time() - self.last_write)) if self.dirty else 5
            for key, _ in sel.select(timeout):
                if key.data == "helper":
                    chunk = os.read(self.helper.stdout.fileno(), 65536).decode(errors="ignore")
                    if not chunk:
                        return
                    hbuf += chunk
                    while "\n" in hbuf:
                        line, hbuf = hbuf.split("\n", 1)
                        self.handle(line.strip())
                else:
                    self.on_cmd(os.read(self.fifo_fd, 4096))
            if self.dirty and time.time() - self.last_write >= DEBOUNCE:
                self.dirty = False
                self.last_write = time.time()
                self.write_config()


def main():
    helper = os.environ.get("ELTO_WINDOWLIST", "/usr/local/bin/elto-windowlist")
    signal.signal(signal.SIGTERM, lambda *a: sys.exit(0))
    Bridge(G.load_theme(), helper).run()


if __name__ == "__main__":
    main()
