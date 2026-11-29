#!/usr/bin/env python3
"""Unit tests for the Waybar config generator. Run: python3 taskbar/test_waybar_gen.py"""
import json, os, re, sys, tempfile, unittest
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
os.environ.setdefault("XDG_RUNTIME_DIR", tempfile.mkdtemp())
os.environ["XDG_CONFIG_HOME"] = tempfile.mkdtemp()
import waybar_gen as G

def theme(opts=None, colors=None, notch=None):
    t = {"colors": {"cream": "#f6f1e4", "creamDark": "#efe9d8", "green": "#283a32", "rust": "#a05040", "inactiveBg": "#e0d9c4"},
         "roles": {"surface": "cream", "surfaceAlt": "creamDark", "text": "green", "accent": "rust", "divider": "inactiveBg"},
         "shape": {"radiusCard": 14}, "fonts": {"sans": "Noto Sans"}, "options": dict(opts or {}), "notch": {"idleHeight": 34}}
    t["colors"].update(colors or {})
    return t

THEMES = {
    "light": theme(),
    "dark": theme(colors={"cream": "#1b1f27", "creamDark": "#252a34", "green": "#e6e9ef", "rust": "#7aa2f7", "inactiveBg": "#323846"}),
    "custom": theme(colors={"cream": "#fafafa", "creamDark": "#e8eaf0", "green": "#222222", "rust": "#3a5ba9"}),
}

class T(unittest.TestCase):
    def test_css_parses_and_uses_tokens(self):
        for name, t in THEMES.items():
            css = G.build_css(t)
            self.assertEqual(css.count("{"), css.count("}"), name)
            self.assertTrue(re.search(r"window#waybar \{ background: rgba\(", css), name)
            self.assertIn(G.role(t, "accent"), css)
            for line in css.splitlines():
                if line.startswith("/*") or line.startswith("}") or not line.strip():
                    continue
                self.assertTrue(line.rstrip().endswith("}") or line.rstrip().endswith("{"), (name, line))
    def test_config_is_json_and_position(self):
        for pos in G.POSITIONS:
            c = G.build_config(theme({"waybarPosition": pos}), [(0, "u1")], 0)
            json.dumps(c)
            self.assertEqual(c["position"], pos)
            self.assertEqual(("width" in c), pos in ("left", "right"))
            self.assertEqual(("height" in c), pos in ("top", "bottom"))
    def test_default_position_follows_notch(self):
        self.assertEqual(G.options(theme())["position"], "bottom")
        self.assertEqual(G.options(theme({"notchMode": "hidden"}))["position"], "top")
        self.assertEqual(G.options(theme({"waybarPosition": "bogus"}))["position"], "bottom")
    def test_notch_margin_only_top_and_notch_shown(self):
        self.assertIn("margin-top", G.build_config(theme({"waybarPosition": "top"})))
        for o in ({"waybarPosition": "bottom"}, {"waybarPosition": "left"}, {"waybarPosition": "top", "notchMode": "hidden"}, {"waybarPosition": "top", "notchMode": "auto-hide"}):
            self.assertNotIn("margin-top", G.build_config(theme(o)), o)
    def test_backend_default_and_unknown(self):
        self.assertEqual(G.options(theme())["backend"], "waybar")
        self.assertEqual(G.options(theme({"taskbarBackend": "x"}))["backend"], "waybar")
        self.assertEqual(G.options(theme({"taskbarBackend": "elto"}))["backend"], "elto")
    def test_buttons_modules(self):
        c = G.build_config(theme(), [(i, "u%d" % i) for i in range(3)], 4)
        self.assertEqual(c["modules-left"], ["custom/w0", "custom/w1", "custom/w2", "custom/wmore"])
    def test_no_hardcoded_green_or_brown_in_source(self):
        src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "waybar_gen.py")).read()
        for h in re.findall(r"#[0-9a-fA-F]{6}", src):
            r, g, b = (int(h[i:i + 2], 16) for i in (1, 3, 5))
            self.assertFalse(g > r + 20 and g > b + 20, "green " + h)
    def test_write_files(self):
        cfg, css = G.write_files(theme(), [(0, "u")], 0)
        json.load(open(cfg)); self.assertTrue(os.path.getsize(css) > 100)

if __name__ == "__main__":
    unittest.main()
