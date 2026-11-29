#!/usr/bin/env python3
"""ElTo taskbar backend: Waybar config + CSS generated from the active theme tokens.
Standard library only. Used by elto-taskbar-backend and by the window bridge (which re-renders the config when the
window set changes). L2 VM verified only, see taskbar/README.md."""
import json, os, re, tempfile

MAX_BUTTONS = 12
POSITIONS = ("top", "bottom", "left", "right")
BAR_HEIGHT = 32
VERT_WIDTH = 56
# only used when the theme has no warn/danger color of its own
FALLBACK_WARN = "#c07a2e"
FALLBACK_DANGER = "#b03a2e"


def root_dir():
    return os.environ.get("ELTO_ROOT") or os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def runtime_dir():
    base = os.environ.get("XDG_RUNTIME_DIR") or os.path.join(tempfile.gettempdir(), "elto-%d" % os.getuid())
    d = os.path.join(base, "elto-waybar")
    os.makedirs(d, mode=0o700, exist_ok=True)
    return d


def config_dir():
    d = os.path.join(os.environ.get("XDG_CONFIG_HOME") or os.path.expanduser("~/.config"), "elto", "waybar")
    os.makedirs(d, exist_ok=True)
    return d


def _load(path):
    try:
        with open(path) as f:
            return json.load(f)
    except Exception:
        return {}


def load_theme(base_path=None, user_path=None):
    base = _load(base_path or os.path.join(root_dir(), "themes", "soft-paper", "theme.json"))
    user = _load(user_path or os.environ.get("ELTO_THEME") or os.path.expanduser("~/.config/elto/theme.json"))
    out = {}
    for sec in ("colors", "roles", "shape", "fonts", "options", "notch"):
        d = dict(base.get(sec) or {})
        d.update(user.get(sec) or {})
        out[sec] = d
    return out


def role(theme, r, default="#808080"):
    c, ro = theme["colors"], theme["roles"]
    n = ro.get(r)
    v = c.get(n) if n in c else c.get(r)
    return v if isinstance(v, str) and re.fullmatch(r"#[0-9a-fA-F]{6}", v) else default


def _rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))


def rgba(h, a):
    r, g, b = _rgb(h)
    return "rgba(%d, %d, %d, %.2f)" % (r, g, b, a)


def on_color(h):
    r, g, b = _rgb(h)
    return "#ffffff" if (0.299 * r + 0.587 * g + 0.114 * b) < 150 else "#1a1a1a"


def options(theme):
    o = theme["options"]
    notch = o.get("notchMode") if o.get("notchMode") in ("show", "hidden", "auto-hide") else "show"
    pos = o.get("waybarPosition")
    if pos not in POSITIONS:
        pos = "bottom" if notch == "show" else "top"
    return {
        "backend": o.get("taskbarBackend") if o.get("taskbarBackend") in ("waybar", "elto") else "waybar",
        "position": pos,
        "notch": notch,
        "hideFullscreen": o.get("waybarHideOnFullscreen") is not False,
        "windowButtons": o.get("waybarWindowButtons") is not False,
    }


def top_margin(theme, opt):
    """Notch band only matters for a top bar while the notch is shown. Notch.qml: the pill is notch.idleHeight tall at the screen top."""
    if opt["position"] == "top" and opt["notch"] == "show":
        return int(theme["notch"].get("idleHeight", 34)) + 6
    return 0


def build_config(theme, windows=(), more=0):
    """windows: list of (slot, uuid). Returns the Waybar config dict."""
    opt = options(theme)
    vert = opt["position"] in ("left", "right")
    cfg = {
        "layer": "top",
        "position": opt["position"],
        "spacing": 6,
        "modules-left": ["custom/w%d" % s for s, _ in windows] + (["custom/wmore"] if more else []),
        "modules-center": ["clock"],
        "modules-right": ["cpu", "memory", "pulseaudio", "network", "battery", "tray"],
        "clock": {"format": "{:%H:%M}" if vert else "{:%a %d %b  %H:%M}", "tooltip-format": "{:%Y-%m-%d %H:%M:%S}"},
        "cpu": {"format": "{usage}%" if vert else "cpu {usage}%", "interval": 5},
        "memory": {"format": "{percentage}%" if vert else "mem {percentage}%", "interval": 5},
        "pulseaudio": {"format": "{volume}%" if vert else "vol {volume}%", "format-muted": "mute", "tooltip": False},
        "network": {"format-wifi": "wifi" if vert else "{essid} {signalStrength}%", "format-ethernet": "wired",
                    "format-disconnected": "off", "tooltip": False},
        "battery": {"format": "{capacity}%", "states": {"warning": 25, "critical": 10}, "tooltip": False},
        "tray": {"spacing": 8, "icon-size": 16},
    }
    if vert:
        cfg["width"] = VERT_WIDTH
    else:
        cfg["height"] = BAR_HEIGHT
    m = top_margin(theme, opt)
    if m:
        cfg["margin-top"] = m
    rt = runtime_dir()
    for slot, uuid in windows:
        cfg["custom/w%d" % slot] = {
            "exec": "cat %s/w%d.json" % (rt, slot), "interval": 1, "return-type": "json", "tooltip": True,
            "on-click": "sh -c 'echo activate %s > %s/cmd'" % (uuid, rt),
        }
    if more:
        cfg["custom/wmore"] = {"exec": "cat %s/more.json" % rt, "interval": 2, "return-type": "json", "tooltip": True}
    return cfg


def build_css(theme):
    opt = options(theme)
    surface, alt = role(theme, "surface", "#f6f1e4"), role(theme, "surfaceAlt", "#efe9d8")
    text, accent, line = role(theme, "text", "#283a32"), role(theme, "accent", "#a05040"), role(theme, "divider", "#e0d9c4")
    warn = theme["colors"].get("warn") if re.fullmatch(r"#[0-9a-fA-F]{6}", str(theme["colors"].get("warn", ""))) else FALLBACK_WARN
    danger = theme["colors"].get("danger") if re.fullmatch(r"#[0-9a-fA-F]{6}", str(theme["colors"].get("danger", ""))) else FALLBACK_DANGER
    radius = int(theme["shape"].get("radiusCard", 14))
    font = str(theme["fonts"].get("sans", "Noto Sans")).replace('"', "")
    edge = {"top": "bottom", "bottom": "top", "left": "right", "right": "left"}[opt["position"]]
    vert = opt["position"] in ("left", "right")
    pad = "4px 2px" if vert else "0 10px"
    return f"""/* generated by elto-taskbar-backend from the active theme; do not edit */
* {{ font-family: "{font}", sans-serif; font-size: 13px; }}
window#waybar {{ background: {rgba(surface, 0.94)}; color: {text}; border-{edge}: 1px solid {line}; }}
.module {{ padding: {pad}; margin: 4px 2px; border-radius: {min(radius, 14)}px; background: {alt}; color: {text}; }}
#clock {{ background: {accent}; color: {on_color(accent)}; font-weight: bold; }}
#battery.warning {{ background: {warn}; color: {on_color(warn)}; }}
#battery.critical {{ background: {danger}; color: {on_color(danger)}; }}
#tray {{ background: {alt}; }}
.wbtn {{ background: {alt}; color: {text}; min-width: {'0' if vert else '96'}px; padding: {pad}; margin: 4px 2px; border-radius: {min(radius, 14)}px; }}
.wbtn.active {{ background: {accent}; color: {on_color(accent)}; }}
"""


def _atomic(path, text):
    tmp = path + ".tmp"
    with open(tmp, "w") as f:
        f.write(text)
    os.replace(tmp, path)


def write_files(theme=None, windows=(), more=0):
    theme = theme or load_theme()
    d = config_dir()
    cfg, css = os.path.join(d, "config.jsonc"), os.path.join(d, "style.css")
    _atomic(cfg, json.dumps(build_config(theme, windows, more), indent=2))
    _atomic(css, build_css(theme))
    return cfg, css


if __name__ == "__main__":
    print("\n".join(write_files()))
