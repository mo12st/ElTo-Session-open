#!/usr/bin/env python3
"""Sandbox tests for elto-world apply/reset wallpaper handling.

Regression: applying or resetting a world whose wallpaper asset is missing
used to write options.wallpaper pointing at a file that was never installed,
turning the desktop blank. The overlay may only point at a wallpaper the
same run actually installed (as the basename the shell looks up in
~/.config/elto/wallpapers/); otherwise the existing value is kept with a
warning.

Run from anywhere:  python3 elto-worlds/tests/test_apply.py
Uses a throwaway HOME/XDG sandbox; touches nothing outside it.
"""
import json
import os
import subprocess
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
ELTO_WORLD = os.path.join(HERE, "..", "elto-world")

WORLD = {
    "name": "testworld",
    "label": "Test World",
    "version": 2,
    "schema_version": 3,
    "id": "testworld",
    "colors": {
        "paper": "#f5f1e6", "ink": "#2b2b26", "muted": "#8a8578",
        "accent": "#3e6b4f", "sel": "#d8e2d5", "line": "#c9c2b2",
        "dis": "#b5b0a2", "alt": "#ece7d9",
    },
    "roles": {
        "surface": "paper", "surfaceAlt": "alt", "text": "ink",
        "textMuted": "muted", "accent": "accent", "selection": "sel",
        "divider": "line", "disabled": "dis",
    },
    "defaults": {
        "wallpaper": "assets/wallpapers/main.jpg",
        "dock": "island", "notch": "clock", "notchMode": "show", "sounds": False,
    },
    "options": {
        "wallpapers": [{"path": "assets/wallpapers/main.jpg", "label": "Main"}],
    },
    "sounds": {"enabled": False, "events": {}},
    "kde": {"colorscheme": {"generate": False}},
}


class ApplyWallpaperTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        root = self.tmp.name
        self.env = dict(os.environ)
        self.env["HOME"] = root
        self.env["XDG_CONFIG_HOME"] = os.path.join(root, ".config")
        self.env["XDG_DATA_HOME"] = os.path.join(root, ".local", "share")
        self.env["XDG_STATE_HOME"] = os.path.join(root, ".local", "state")
        self.env.pop("ELTO_THEME", None)
        self.wdir = os.path.join(root, "testworld")
        os.makedirs(self.wdir)
        with open(os.path.join(self.wdir, "world.json"), "w") as f:
            json.dump(WORLD, f)
        self.overlay = os.path.join(self.env["XDG_CONFIG_HOME"], "elto", "theme.json")

    def tearDown(self):
        self.tmp.cleanup()

    def cli(self, *args):
        proc = subprocess.run([ELTO_WORLD] + list(args),
                              capture_output=True, text=True, env=self.env)
        try:
            return proc.returncode, json.loads(proc.stdout)
        except json.JSONDecodeError:
            self.fail("non-JSON output (rc=%d): %s %s" % (proc.returncode, proc.stdout, proc.stderr))

    def write_overlay(self, options):
        os.makedirs(os.path.dirname(self.overlay), exist_ok=True)
        with open(self.overlay, "w") as f:
            json.dump({"name": "whatever", "options": options}, f)

    def read_overlay(self):
        with open(self.overlay) as f:
            return json.load(f)

    def add_wallpaper_asset(self):
        asset_dir = os.path.join(self.wdir, "assets", "wallpapers")
        os.makedirs(asset_dir)
        with open(os.path.join(asset_dir, "main.jpg"), "wb") as f:
            f.write(b"\xff\xd8\xff\xd9")

    def add_konsole(self, text="[Background]\nColor=1,2,3\n"):
        d = os.path.join(self.wdir, "assets", "konsole")
        os.makedirs(d, exist_ok=True)
        with open(os.path.join(d, "Test.colorscheme"), "w") as f:
            f.write(text)
        w = dict(WORLD)
        w["konsole"] = {"scheme": "assets/konsole/Test.colorscheme"}
        with open(os.path.join(self.wdir, "world.json"), "w") as f:
            json.dump(w, f)

    def test_konsole_part_copies_scheme_and_sets_default_profile(self):
        self.add_konsole()
        krc = os.path.join(self.env["XDG_CONFIG_HOME"], "konsolerc")
        os.makedirs(os.path.dirname(krc), exist_ok=True)
        with open(krc, "w") as f:
            f.write("[Desktop Entry]\nDefaultProfile=Mine.profile\n\n[KonsoleWindow]\nShowMenuBarByDefault=false\n")
        rc, out = self.cli("apply", self.wdir)
        self.assertEqual(rc, 0, out)
        kd = os.path.join(self.env["XDG_DATA_HOME"], "konsole")
        self.assertTrue(os.path.isfile(os.path.join(kd, "Test.colorscheme")))
        with open(os.path.join(kd, "ElTo.profile")) as f:
            prof = f.read()
        self.assertIn("ColorScheme=Test", prof)
        for bad in ("Command", "Exec", "Arguments"):
            self.assertNotIn(bad, prof)
        with open(krc) as f:
            txt = f.read()
        self.assertIn("DefaultProfile=ElTo.profile", txt)
        self.assertNotIn("Mine.profile", txt)
        self.assertIn("ShowMenuBarByDefault=false", txt)
        self.assertTrue(any(st["step"] == "konsole-scheme" for st in out["steps"]))

    def test_konsole_dry_run_writes_nothing(self):
        self.add_konsole()
        rc, out = self.cli("apply", self.wdir, "--dry-run")
        self.assertEqual(rc, 0, out)
        self.assertFalse(os.path.exists(os.path.join(self.env["XDG_DATA_HOME"], "konsole")))
        self.assertTrue(any(st["step"] == "konsole-scheme" and st["status"] == "dry-run" for st in out["steps"]))

    def test_konsole_scheme_that_runs_a_program_is_rejected(self):
        self.add_konsole("[General]\nCommand=/bin/sh\n")
        rc, out = self.cli("check", self.wdir)
        self.assertNotEqual(rc, 0)
        self.assertTrue(any("run a program" in e for e in out["errors"]), out)

    def test_konsole_scheme_path_must_be_under_assets_konsole(self):
        w = dict(WORLD)
        w["konsole"] = {"scheme": "../x.colorscheme"}
        with open(os.path.join(self.wdir, "world.json"), "w") as f:
            json.dump(w, f)
        rc, out = self.cli("check", self.wdir)
        self.assertNotEqual(rc, 0)

    def test_bar_tokens_validate_and_reach_overlay(self):
        w = dict(WORLD)
        w["bar"] = {"style": "pill", "pillBorder": "accent", "pillText": "ink", "pillFill": 0.8, "pillHeight": 30}
        with open(os.path.join(self.wdir, "world.json"), "w") as f:
            json.dump(w, f)
        rc, out = self.cli("apply", self.wdir)
        self.assertEqual(rc, 0, out)
        self.assertEqual(self.read_overlay()["bar"]["pillHeight"], 30)

    def test_bad_bar_tokens_are_rejected(self):
        for bad in ({"style": "bubble"}, {"pillText": "nope"}, {"pillFill": 2}, {"pillHeight": 5}, {"colorful": 1}):
            w = dict(WORLD)
            w["bar"] = bad
            with open(os.path.join(self.wdir, "world.json"), "w") as f:
                json.dump(w, f)
            rc, out = self.cli("check", self.wdir)
            self.assertNotEqual(rc, 0, bad)

    def test_monitor_card_default_reaches_overlay_and_bad_value_is_rejected(self):
        w = dict(WORLD)
        w["defaults"] = dict(WORLD["defaults"], monitorCard="on")
        with open(os.path.join(self.wdir, "world.json"), "w") as f:
            json.dump(w, f)
        rc, out = self.cli("apply", self.wdir)
        self.assertEqual(rc, 0, out)
        self.assertEqual(self.read_overlay()["options"]["monitorCard"], "on")
        w["defaults"] = dict(WORLD["defaults"], monitorCard="yes")
        with open(os.path.join(self.wdir, "world.json"), "w") as f:
            json.dump(w, f)
        rc, out = self.cli("check", self.wdir)
        self.assertNotEqual(rc, 0)

    def test_missing_asset_keeps_existing_wallpaper(self):
        self.write_overlay({"wallpaper": "my-old.jpg"})
        rc, out = self.cli("apply", self.wdir)
        self.assertEqual(rc, 0, out)
        opts = self.read_overlay()["options"]
        self.assertEqual(opts.get("wallpaper"), "my-old.jpg")
        self.assertTrue(any("not installed" in w and "my-old.jpg" in w
                            for w in out["warnings"]), out["warnings"])

    def test_missing_asset_fresh_overlay_sets_nothing(self):
        rc, out = self.cli("apply", self.wdir)
        self.assertEqual(rc, 0, out)
        opts = self.read_overlay()["options"]
        self.assertNotIn("wallpaper", opts)
        self.assertTrue(any("not installed" in w for w in out["warnings"]), out["warnings"])

    def test_installed_asset_sets_basename(self):
        self.add_wallpaper_asset()
        rc, out = self.cli("apply", self.wdir)
        self.assertEqual(rc, 0, out)
        opts = self.read_overlay()["options"]
        self.assertEqual(opts.get("wallpaper"), "main.jpg")
        installed = os.path.join(self.env["XDG_CONFIG_HOME"], "elto", "wallpapers", "main.jpg")
        self.assertTrue(os.path.isfile(installed))

    def test_reset_missing_asset_keeps_user_pick(self):
        self.add_wallpaper_asset()
        rc, out = self.cli("apply", self.wdir)
        self.assertEqual(rc, 0, out)
        self.assertEqual(self.read_overlay()["options"].get("wallpaper"), "main.jpg")
        # user overrides the wallpaper, then the asset disappears from the world dir
        overlay = self.read_overlay()
        overlay["options"]["wallpaper"] = "user-pick.jpg"
        self.write_overlay(overlay["options"])
        os.remove(os.path.join(self.wdir, "assets", "wallpapers", "main.jpg"))
        rc, out = self.cli("reset", self.wdir)
        self.assertEqual(rc, 0, out)
        opts = self.read_overlay()["options"]
        self.assertEqual(opts.get("wallpaper"), "user-pick.jpg")
        self.assertTrue(any("not installed" in w and "user-pick.jpg" in w
                            for w in out["warnings"]), out["warnings"])

    def add_launcher_asset(self):
        asset_dir = os.path.join(self.wdir, "assets")
        os.makedirs(asset_dir, exist_ok=True)
        with open(os.path.join(asset_dir, "launcher.png"), "wb") as f:
            f.write(b"\x89PNG\r\n\x1a\n")

    def world_with_dock(self):
        world = dict(WORLD)
        world["dock"] = {"launcherMark": "logo", "launcherLogo": "assets/launcher.png"}
        with open(os.path.join(self.wdir, "world.json"), "w") as f:
            json.dump(world, f)

    def test_launcher_logo_rewritten_absolute(self):
        # Dock.qml resolves relative launcherLogo against the shell root, so
        # apply must write an absolute path into the overlay.
        self.world_with_dock()
        self.add_launcher_asset()
        rc, out = self.cli("apply", self.wdir)
        self.assertEqual(rc, 0, out)
        dock = self.read_overlay()["dock"]
        self.assertEqual(dock.get("launcherMark"), "logo")
        self.assertEqual(dock.get("launcherLogo"),
                         os.path.join(self.wdir, "assets", "launcher.png"))
        self.assertTrue(os.path.isabs(dock["launcherLogo"]))
        self.assertTrue(os.path.isfile(dock["launcherLogo"]))

    def test_launcher_logo_missing_asset_falls_back_to_label(self):
        self.world_with_dock()
        rc, out = self.cli("apply", self.wdir)
        self.assertEqual(rc, 0, out)
        dock = self.read_overlay()["dock"]
        self.assertNotIn("launcherLogo", dock)
        self.assertTrue(any("launcherLogo" in w and "label" in w
                            for w in out["warnings"]), out["warnings"])

    def test_launcher_logo_unknown_mark_warns(self):
        world = dict(WORLD)
        world["dock"] = {"launcherMark": "banana"}
        with open(os.path.join(self.wdir, "world.json"), "w") as f:
            json.dump(world, f)
        rc, out = self.cli("apply", self.wdir)
        self.assertEqual(rc, 0, out)
        self.assertTrue(any("launcherMark" in w for w in out["warnings"]), out["warnings"])


# ---------------------------------------------------------------- rice parts

SVG = '<svg xmlns="http://www.w3.org/2000/svg"><rect width="10" height="10"/></svg>'


def build_rice_dir(root):
    """A fake installed rice dir covering both aurorae layouts."""
    rd = os.path.join(root, "rice")
    def w(rel, content):
        p = os.path.join(rd, rel)
        os.makedirs(os.path.dirname(p), exist_ok=True)
        mode = "wb" if isinstance(content, bytes) else "w"
        with open(p, mode) as f:
            f.write(content)
    w("color-schemes/TestRice.colors", "[General]\nName=TestRice\n")
    # split layout (WhiteSur-style): rc + variant svg dir + common assets
    w("aurorae/main/TestRicerc", "[General]\nActiveTextColor=68,68,68\n")
    w("aurorae/main/TestRice/decoration.svg", SVG)
    w("aurorae/main/TestRice-darkrc", "[General]\nActiveTextColor=240,240,240\n")
    w("aurorae/main/TestRice-dark/decoration.svg", SVG)
    w("aurorae/common/assets/close.svg", SVG)
    w("aurorae/common/assets-dark/close.svg", SVG.replace("rect", "circle"))
    w("aurorae/metadata.desktop", "[Desktop Entry]\nName=TestRice\n")
    w("aurorae/metadata.json", "{}\n")
    # self-contained layout (Graphite-style)
    w("aurorae/Solo/Solorc", "[General]\nActiveTextColor=1,2,3\n")
    w("aurorae/Solo/decoration.svg", SVG)
    w("aurorae/Solo/close.svg", SVG)
    # wallpapers: packaged dir and plain file
    w("wallpaper/TestWp/contents/images/1920x1080.png", b"small")
    w("wallpaper/TestWp/contents/images/2560x1440.png", b"largest-image-bytes")
    w("wallpaper/plain.png", b"plain-image")
    # plasma desktop theme
    w("plasma/desktoptheme/TestTheme/metadata.json", "{}\n")
    w("plasma/desktoptheme/TestTheme/widgets/panel.svg", SVG)
    return rd


class RicePartsTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        root = self.tmp.name
        self.env = dict(os.environ)
        self.env["HOME"] = root
        self.env["XDG_CONFIG_HOME"] = os.path.join(root, ".config")
        self.env["XDG_DATA_HOME"] = os.path.join(root, ".local", "share")
        self.env["XDG_STATE_HOME"] = os.path.join(root, ".local", "state")
        self.env.pop("ELTO_THEME", None)
        self.rdir = build_rice_dir(root)
        self.overlay = os.path.join(self.env["XDG_CONFIG_HOME"], "elto", "theme.json")

    def tearDown(self):
        self.tmp.cleanup()

    def cli(self, *args):
        proc = subprocess.run([ELTO_WORLD] + list(args),
                              capture_output=True, text=True, env=self.env)
        try:
            return proc.returncode, json.loads(proc.stdout)
        except json.JSONDecodeError:
            self.fail("non-JSON output (rc=%d): %s %s" % (proc.returncode, proc.stdout, proc.stderr))

    def write_profile(self, variants):
        path = os.path.join(self.tmp.name, "profile.json")
        with open(path, "w") as f:
            json.dump({"variants": variants, "notReproduced": ["plasmoids"]}, f)
        return path

    def test_applyrice_applies_parts_bar_and_shape(self):
        prof = self.write_profile([{"name": "Full", "colorscheme": "TestRice", "aurorae": "TestRice",
                                    "wallpaper": "TestWp", "bar": "top-bar",
                                    "shape": {"radiusWindow": 9}}])
        rc, out = self.cli("applyrice", self.rdir, prof, "Full")
        self.assertEqual(rc, 0, out)
        self.assertEqual([r["part"] for r in out["results"]], ["colorscheme", "aurorae", "wallpaper"])
        self.assertTrue(all(r["ok"] for r in out["results"]))
        self.assertEqual(out["not_reproduced"], ["plasmoids"])
        with open(self.overlay) as f:
            ov = json.load(f)
        self.assertEqual(ov["layout"]["bar"], "top-bar")
        self.assertEqual(ov["shape"]["radiusWindow"], 9)

    def test_applyrice_reports_missing_part_not_guessing(self):
        prof = self.write_profile([{"name": "Bad", "colorscheme": "NoSuchScheme", "bar": "top-bar"}])
        rc, out = self.cli("applyrice", self.rdir, prof, "Bad")
        self.assertEqual(rc, 1)
        self.assertFalse(out["ok"])
        self.assertFalse(out["results"][0]["ok"])

    def test_applyrice_unknown_variant(self):
        prof = self.write_profile([{"name": "A", "bar": "top-bar"}])
        rc, out = self.cli("applyrice", self.rdir, prof, "B")
        self.assertEqual(rc, 1)

    def test_shipped_profiles_name_only_known_keys(self):
        here = os.path.dirname(os.path.abspath(__file__))
        with open(os.path.join(here, "..", "manager", "rices", "profiles.json")) as f:
            profs = json.load(f)
        keys = {"name", "colorscheme", "aurorae", "kvantum", "wallpaper", "desktoptheme", "bar", "shape"}
        for rid, p in profs.items():
            self.assertTrue(p["notReproduced"], rid)
            for v in p["variants"]:
                self.assertLessEqual(set(v), keys, rid)

    def test_parts_lists_every_format(self):
        rc, out = self.cli("parts", self.rdir)
        self.assertEqual(rc, 0, out)
        p = out["parts"]
        self.assertEqual(p["colorschemes"], ["TestRice"])
        self.assertEqual(p["aurorae"], ["Solo", "TestRice", "TestRice-dark"])
        self.assertEqual(p["wallpapers"], ["TestWp", "plain.png"])
        self.assertEqual(p["desktopthemes"], ["TestTheme"])

    def test_apply_colorscheme(self):
        rc, out = self.cli("applypart", self.rdir, "colorscheme", "TestRice")
        self.assertEqual(rc, 0, out)
        dst = os.path.join(self.env["XDG_DATA_HOME"], "color-schemes", "TestRice.colors")
        self.assertTrue(os.path.isfile(dst))
        step = [s for s in out["steps"] if s["step"] == "kde-apply"][0]
        self.assertIn(step["status"], ("done", "failed", "skipped"))  # tool may be absent here

    def test_apply_aurorae_split_layout_light_gets_light_assets(self):
        rc, out = self.cli("applypart", self.rdir, "aurorae", "TestRice")
        self.assertEqual(rc, 0, out)
        theme = os.path.join(self.env["XDG_DATA_HOME"], "aurorae", "themes", "TestRice")
        self.assertTrue(os.path.isfile(os.path.join(theme, "TestRicerc")))
        self.assertTrue(os.path.isfile(os.path.join(theme, "decoration.svg")))
        with open(os.path.join(theme, "close.svg")) as f:
            self.assertIn("rect", f.read())  # from common/assets, not assets-dark
        self.assertTrue(os.path.isfile(os.path.join(theme, "metadata.json")))

    def test_apply_aurorae_dark_variant_gets_dark_assets(self):
        rc, out = self.cli("applypart", self.rdir, "aurorae", "TestRice-dark")
        self.assertEqual(rc, 0, out)
        theme = os.path.join(self.env["XDG_DATA_HOME"], "aurorae", "themes", "TestRice-dark")
        self.assertTrue(os.path.isfile(os.path.join(theme, "TestRice-darkrc")))
        with open(os.path.join(theme, "close.svg")) as f:
            self.assertIn("circle", f.read())  # assets-dark won

    def test_apply_aurorae_self_contained(self):
        rc, out = self.cli("applypart", self.rdir, "aurorae", "Solo")
        self.assertEqual(rc, 0, out)
        theme = os.path.join(self.env["XDG_DATA_HOME"], "aurorae", "themes", "Solo")
        self.assertTrue(os.path.isfile(os.path.join(theme, "Solorc")))
        self.assertTrue(os.path.isfile(os.path.join(theme, "close.svg")))

    def test_apply_wallpaper_sets_overlay(self):
        rc, out = self.cli("applypart", self.rdir, "wallpaper", "TestWp")
        self.assertEqual(rc, 0, out)
        dst = os.path.join(self.env["XDG_CONFIG_HOME"], "elto", "wallpapers", "2560x1440.png")
        self.assertTrue(os.path.isfile(dst))  # largest resolution won
        with open(self.overlay) as f:
            ov = json.load(f)
        self.assertEqual(ov["options"]["wallpaper"], "2560x1440.png")

    def test_apply_desktoptheme_copies_with_honest_note(self):
        rc, out = self.cli("applypart", self.rdir, "desktoptheme", "TestTheme")
        self.assertEqual(rc, 0, out)
        dst = os.path.join(self.env["XDG_DATA_HOME"], "plasma", "desktoptheme",
                           "TestTheme", "widgets", "panel.svg")
        self.assertTrue(os.path.isfile(dst))
        self.assertTrue(any(s["step"] == "desktoptheme-note" for s in out["steps"]))

    def test_bad_part_name_rejected(self):
        rc, out = self.cli("applypart", self.rdir, "wallpaper", "../../etc")
        self.assertEqual(rc, 1)
        self.assertFalse(out["ok"])

    def test_unknown_variant_fails_and_writes_nothing(self):
        rc, out = self.cli("applypart", self.rdir, "aurorae", "Nope")
        self.assertEqual(rc, 1)
        self.assertFalse(out["ok"])
        self.assertFalse(os.path.isdir(os.path.join(self.env["XDG_DATA_HOME"], "aurorae")))


def build_kde_import(root, category):
    """One imported KDE item dir per category, in the layouts the store
    actually serves (raw files at the root, theme dirs, nested packages)."""
    d = os.path.join(root, "kde-" + category)
    def w(rel, content="x"):
        p = os.path.join(d, rel)
        os.makedirs(os.path.dirname(p), exist_ok=True)
        with open(p, "w") as f:
            f.write(content)
    if category == "color-scheme":
        w("calm-paper.colors", "[General]\nName=Calm Paper\n")
    elif category == "window-frame":
        w("PaperDeco/PaperDecorc", "[General]\ntitlebar")
        w("PaperDeco/close.svg", "<svg/>")
        w("PaperDeco/metadata.desktop", "[Desktop Entry]\nName=Paper\n")
    elif category == "wallpapers":
        w("calm.png", "png")
        w("PaperMountains/contents/images/1920x1080.png", "small")
        w("PaperMountains/contents/images/2560x1440.png", "largest-one")
    elif category == "cursor":
        w("Pink/cursors/left_ptr", "cur")
        w("Pink/cursors/hand2", "cur2")
        w("Pink/index.theme", "[Icon Theme]\nName=Pink\n")
    elif category == "icons":
        w("Tiberius/index.theme", "[Icon Theme]\nName=Tiberius\n")
        w("Tiberius/16/apps/term.png", "png")
        w("Tiberius/scalable/apps/edit.svg", "<svg/>")
    elif category == "sounds":
        w("freedawn/index.theme", "[Sound Theme]\nName=freedawn\n")
        w("freedawn/stereo/click.oga", "oga")
        w("freedawn/stereo/bell.oga", "oga2")
    elif category == "widgets":
        w("Redacted/Redacted.kvconfig", "[General]\nauthor=x\n")
        w("Redacted/Redacted.svg", "<svg/>")
    return d


class KdePartsTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        root = self.tmp.name
        self.env = dict(os.environ)
        self.env["HOME"] = root
        self.env["XDG_CONFIG_HOME"] = os.path.join(root, ".config")
        self.env["XDG_DATA_HOME"] = os.path.join(root, ".local", "share")
        self.env["XDG_STATE_HOME"] = os.path.join(root, ".local", "state")
        self.env.pop("ELTO_THEME", None)
        self.overlay = os.path.join(self.env["XDG_CONFIG_HOME"], "elto", "theme.json")

    def tearDown(self):
        self.tmp.cleanup()

    def cli(self, *args):
        proc = subprocess.run([ELTO_WORLD] + list(args),
                              capture_output=True, text=True, env=self.env)
        try:
            return proc.returncode, json.loads(proc.stdout)
        except json.JSONDecodeError:
            self.fail("non-JSON output (rc=%d): %s %s" % (proc.returncode, proc.stdout, proc.stderr))

    def imp(self, category):
        return build_kde_import(self.tmp.name, category)

    def test_kdeparts_lists_each_category(self):
        expect = {
            "color-scheme": {"colorscheme": ["calm-paper"]},
            "window-frame": {"aurorae": ["PaperDeco"]},
            "wallpapers": {"wallpaper": ["PaperMountains", "calm.png"]},
            "cursor": {"cursor": ["Pink"]},
            "icons": {"icons": ["Tiberius"]},
            "sounds": {"sounds": ["freedawn"]},
            "widgets": {"kvantum": ["Redacted"]},
        }
        for cat, want in expect.items():
            rc, out = self.cli("kdeparts", self.imp(cat), cat)
            self.assertEqual(rc, 0, (cat, out))
            self.assertEqual(out["parts"], want, cat)

    def _sys_font(self):
        import glob
        fs = glob.glob("/usr/share/fonts/**/*.ttf", recursive=True)
        if not fs:
            self.skipTest("no system ttf for the font apply test")
        return fs[0]

    def test_fonts_parts_and_apply_sets_overlay_role(self):
        import shutil
        src = self._sys_font()
        d = os.path.join(self.tmp.name, "kde-fonts")
        os.makedirs(os.path.join(d, "pack"))
        name = os.path.basename(src)
        shutil.copy(src, os.path.join(d, "pack", name))
        shutil.copy(src, os.path.join(d, "pack", "._" + name))  # macOS junk
        rc, out = self.cli("kdeparts", d, "fonts")
        self.assertEqual(rc, 0, out)
        self.assertEqual(out["parts"]["font-sans"], [name])
        self.assertEqual(set(out["parts"]), {"font-sans", "font-serif", "font-mono"})
        rc, out = self.cli("applypart", d, "font-mono", name)
        self.assertEqual(rc, 0, out)
        self.assertTrue(os.path.isfile(os.path.join(self.env["XDG_DATA_HOME"], "fonts", "elto", name)))
        ov = json.load(open(os.path.join(self.env["XDG_CONFIG_HOME"], "elto", "theme.json")))
        self.assertEqual(ov["fonts"]["mono"], out["family"])
        self.assertNotIn("sans", ov["fonts"])
        rc, out = self.cli("applypart", d, "font-sans", "../evil.ttf")
        self.assertEqual(rc, 1, out)

    def test_setoption_whitelist(self):
        rc, out = self.cli("setoption", "dock", "side-rail")
        self.assertEqual(rc, 0, out)
        rc, out = self.cli("setoption", "taskbarMode", "hidden")
        self.assertEqual(rc, 0, out)
        rc, out = self.cli("setoption", "notchAutoHideMs", "800")
        self.assertEqual(rc, 0, out)
        rc, out = self.cli("status")
        self.assertEqual(out["options"], {"dock": "side-rail", "taskbarMode": "hidden", "notchAutoHideMs": 800})
        for k, v in (("dock", "evil"), ("notchMode", "nope"), ("taskbarMode", "off"), ("notchAutoHideMs", "99999"),
                     ("notchRespectFullscreen", "1"), ("wallpaper", "x")):
            rc, out = self.cli("setoption", k, v)
            self.assertEqual(rc, 1, (k, out))

    def test_setoption_waybar_keys(self):
        for k, v in (("taskbarBackend", '"elto"'), ("waybarPosition", '"left"'),
                     ("waybarHideOnFullscreen", "false"), ("waybarWindowButtons", "false")):
            rc, out = self.cli("setoption", k, v)
            self.assertEqual(rc, 0, (k, out))
        rc, out = self.cli("status")
        self.assertEqual(out["options"], {"taskbarBackend": "elto", "waybarPosition": "left",
                                          "waybarHideOnFullscreen": False, "waybarWindowButtons": False})
        for k, v in (("taskbarBackend", "gnome"), ("waybarPosition", "middle"),
                     ("waybarHideOnFullscreen", "1"), ("waybarWindowButtons", '"yes"')):
            rc, out = self.cli("setoption", k, v)
            self.assertEqual(rc, 1, (k, out))

    def test_kdeparts_boot_menu_is_empty(self):
        d = os.path.join(self.tmp.name, "kde-boot-menu")
        os.makedirs(os.path.join(d, "dnd"))
        open(os.path.join(d, "dnd", "theme.txt"), "w").write("x")
        rc, out = self.cli("kdeparts", d, "boot-menu")
        self.assertEqual(rc, 0, out)
        self.assertEqual(out["parts"], {})

    def test_apply_colorscheme_raw_at_root(self):
        rc, out = self.cli("applypart", self.imp("color-scheme"), "colorscheme", "calm-paper")
        self.assertEqual(rc, 0, out)
        dst = os.path.join(self.env["XDG_DATA_HOME"], "color-schemes", "calm-paper.colors")
        self.assertTrue(os.path.isfile(dst))

    def test_apply_aurorae_root_layout(self):
        rc, out = self.cli("applypart", self.imp("window-frame"), "aurorae", "PaperDeco")
        self.assertEqual(rc, 0, out)
        dst = os.path.join(self.env["XDG_DATA_HOME"], "aurorae", "themes", "PaperDeco")
        self.assertTrue(os.path.isfile(os.path.join(dst, "PaperDecorc")))
        self.assertTrue(os.path.isfile(os.path.join(dst, "close.svg")))

    def test_apply_wallpaper_raw_file(self):
        rc, out = self.cli("applypart", self.imp("wallpapers"), "wallpaper", "calm.png")
        self.assertEqual(rc, 0, out)
        dst = os.path.join(self.env["XDG_CONFIG_HOME"], "elto", "wallpapers", "calm.png")
        self.assertTrue(os.path.isfile(dst))
        with open(self.overlay) as f:
            self.assertEqual(json.load(f)["options"]["wallpaper"], "calm.png")

    def test_apply_wallpaper_nested_package(self):
        rc, out = self.cli("applypart", self.imp("wallpapers"), "wallpaper", "PaperMountains")
        self.assertEqual(rc, 0, out)
        dst = os.path.join(self.env["XDG_CONFIG_HOME"], "elto", "wallpapers", "2560x1440.png")
        self.assertTrue(os.path.isfile(dst))  # largest resolution won

    def test_apply_cursor_copies_theme_dir(self):
        rc, out = self.cli("applypart", self.imp("cursor"), "cursor", "Pink")
        self.assertEqual(rc, 0, out)
        dst = os.path.join(self.env["XDG_DATA_HOME"], "icons", "Pink")
        self.assertTrue(os.path.isfile(os.path.join(dst, "cursors", "left_ptr")))
        self.assertTrue(os.path.isfile(os.path.join(dst, "index.theme")))
        self.assertTrue(any(s["step"] == "cursor-note" for s in out["steps"]))
        # the libXcursor default link is data and always written, tools or not
        default_meta = os.path.join(self.env["XDG_DATA_HOME"], "icons", "default", "index.theme")
        self.assertTrue(os.path.isfile(default_meta))
        with open(default_meta) as f:
            self.assertIn("Inherits=Pink", f.read())
        # every settings target a KWin Wayland session reads is written,
        # with or without kwriteconfig6/plasma-apply-cursortheme
        cfg = self.env["XDG_CONFIG_HOME"]
        for rel, key in (("kcminputrc", "cursorTheme=Pink"),
                         ("kdeglobals", "cursorTheme=Pink"),
                         (os.path.join("gtk-3.0", "settings.ini"), "gtk-cursor-theme-name=Pink"),
                         (os.path.join("gtk-4.0", "settings.ini"), "gtk-cursor-theme-name=Pink")):
            path = os.path.join(cfg, rel)
            self.assertTrue(os.path.isfile(path), rel)
            with open(path) as f:
                self.assertIn(key, f.read(), rel)
        self.assertTrue(any(s["step"] == "cursor-live" for s in out["steps"]))

    def test_ini_set_preserves_other_groups(self):
        rc, out = self.cli("applypart", self.imp("cursor"), "cursor", "Pink")
        self.assertEqual(rc, 0, out)
        cfg = self.env["XDG_CONFIG_HOME"]
        with open(os.path.join(cfg, "kcminputrc"), "w") as f:
            f.write("[Keyboard]\nNumLock=0\n[Mouse]\ncursorTheme=Old\ncursorSize=24\n")
        rc, out = self.cli("applypart", self.imp("cursor"), "cursor", "Pink")
        self.assertEqual(rc, 0, out)
        with open(os.path.join(cfg, "kcminputrc")) as f:
            text = f.read()
        self.assertIn("[Keyboard]", text)
        self.assertIn("NumLock=0", text)
        self.assertIn("cursorSize=24", text)
        self.assertIn("cursorTheme=Pink", text)
        self.assertNotIn("cursorTheme=Old", text)

    def test_apply_icons_copies_theme_dir(self):
        rc, out = self.cli("applypart", self.imp("icons"), "icons", "Tiberius")
        self.assertEqual(rc, 0, out)
        dst = os.path.join(self.env["XDG_DATA_HOME"], "icons", "Tiberius")
        self.assertTrue(os.path.isfile(os.path.join(dst, "index.theme")))
        self.assertTrue(os.path.isfile(os.path.join(dst, "16", "apps", "term.png")))
        self.assertTrue(any(s["step"] == "icons-note" for s in out["steps"]))

    def test_apply_sounds_copies_theme_dir(self):
        rc, out = self.cli("applypart", self.imp("sounds"), "sounds", "freedawn")
        self.assertEqual(rc, 0, out)
        dst = os.path.join(self.env["XDG_DATA_HOME"], "sounds", "freedawn")
        self.assertTrue(os.path.isfile(os.path.join(dst, "stereo", "click.oga")))
        self.assertTrue(any(s["step"] == "sounds-note" for s in out["steps"]))

    def test_apply_kvantum_copies_and_selects(self):
        rc, out = self.cli("applypart", self.imp("widgets"), "kvantum", "Redacted")
        self.assertEqual(rc, 0, out)
        dst = os.path.join(self.env["XDG_CONFIG_HOME"], "Kvantum", "Redacted")
        self.assertTrue(os.path.isfile(os.path.join(dst, "Redacted.kvconfig")))
        with open(os.path.join(self.env["XDG_CONFIG_HOME"], "Kvantum", "kvantum.kvconfig")) as f:
            self.assertIn("theme=Redacted", f.read())

    def test_apply_missing_cursor_variant_fails(self):
        rc, out = self.cli("applypart", self.imp("cursor"), "cursor", "Nope")
        self.assertEqual(rc, 1)
        self.assertFalse(out["ok"])

    def test_unknown_format_message_lists_new_formats(self):
        rc, out = self.cli("applypart", self.imp("cursor"), "bogus", "Pink")
        self.assertEqual(rc, 1)
        self.assertIn("kvantum", out["error"])


class AuroraeFollowRadiusTest(ApplyWallpaperTest):
    """The Aurorae frame's outer corner radius follows the world's shape.radiusWindow
    (app radius + the 10 px border; 0 stays square)."""

    def decoration(self, radius):
        w = json.loads(json.dumps(WORLD))
        w["shape"] = {"radiusWindow": radius}
        with open(os.path.join(self.wdir, "world.json"), "w") as f:
            json.dump(w, f)
        rc, out = self.cli("apply", self.wdir)
        self.assertEqual(rc, 0, out)
        p = os.path.join(self.env["XDG_DATA_HOME"], "aurorae", "themes", "ElTotestworld", "decoration.svg")
        with open(p) as f:
            return f.read()

    def test_classic_22_gives_outer_32(self):
        svg = self.decoration(22)
        self.assertIn('viewBox="0 0 84 84"', svg)
        self.assertIn("A32 32 0 0 1", svg)
        self.assertIn('id="decoration-inactive-bottomleft"', svg)

    def test_square_world_has_no_arcs(self):
        svg = self.decoration(0)
        self.assertNotIn(" A", svg)
        self.assertIn('viewBox="0 0 40 62"', svg)

    def test_small_and_huge_radius(self):
        self.assertIn("A12 12 0 0 1", self.decoration(2))
        self.assertIn("A40 40 0 0 1", self.decoration(60))   # clamped

    def test_rc_file_is_named_after_the_theme_folder(self):
        # Aurorae reads <X-KDE-PluginInfo-Name>rc from the theme folder. A copy named after the
        # template (ElToClassicrc) is ignored and KWin falls back to 5 px default borders.
        self.decoration(22)
        d = os.path.join(self.env["XDG_DATA_HOME"], "aurorae", "themes", "ElTotestworld")
        names = sorted(os.listdir(d))
        self.assertIn("ElTotestworldrc", names)
        self.assertNotIn("ElToClassicrc", names)
        rc = open(os.path.join(d, "ElTotestworldrc")).read()
        self.assertIn("BorderLeft=10", rc)
        self.assertIn("X-KDE-PluginInfo-Name=ElTotestworld", open(os.path.join(d, "metadata.desktop")).read())

    def test_helper_values(self):
        import importlib.machinery, importlib.util
        l = importlib.machinery.SourceFileLoader("ew", ELTO_WORLD)
        spec = importlib.util.spec_from_loader("ew", l)
        m = importlib.util.module_from_spec(spec)
        l.exec_module(m)
        self.assertEqual([m.aurorae_outer_radius(x) for x in (0, 10, 14, 22, 24, 99)], [0, 20, 24, 32, 34, 40])
        self.assertIsNone(m.aurorae_outer_radius(None))
        self.assertIsNone(m.aurorae_outer_radius(-3))


if __name__ == "__main__":
    unittest.main()
