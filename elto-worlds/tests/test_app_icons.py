#!/usr/bin/env python3
"""Every visible ElTo app has an original named icon that the packaging installs into hicolor (L1)."""
import os
import re
import subprocess
import sys
import unittest
import xml.etree.ElementTree as ET

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
ICONS = os.path.join(ROOT, "icons", "apps")
ALLOWED = {"#3a5ba9", "#c07a2e", "#f3f6fb", "#c9d4ea", "#1b2a55", "#ffffff"}


def desktop_files():
    out = []
    for base, dirs, files in os.walk(ROOT):
        dirs[:] = [d for d in dirs if d not in (".git", "spike", "worlds", "aurorae", "node_modules")]
        for f in files:
            if f.endswith(".desktop"):
                out.append(os.path.join(base, f))
    return out


def entry(path):
    d = {}
    with open(path) as f:
        for line in f:
            if "=" in line and not line.startswith("["):
                k, v = line.rstrip("\n").split("=", 1)
                d.setdefault(k, v)
    return d


class AppIconTest(unittest.TestCase):
    def test_every_visible_app_has_a_named_icon_file(self):
        seen = 0
        for p in desktop_files():
            e = entry(p)
            if e.get("Type") != "Application":
                continue
            seen += 1
            icon = e.get("Icon", "")
            if e.get("NoDisplay") == "true" and not icon:
                continue
            self.assertTrue(re.fullmatch(r"[a-z0-9-]+", icon), "%s: Icon must be a bare icon name, got %r" % (p, icon))
            if p == os.path.join(ROOT, "iso-clean", "calamares", "elto-install.desktop"):
                # The live-only installer uses the approved green identity PNG.
                self.assertEqual(icon, "elto-install")
                png = os.path.join(ROOT, "iso-clean", "calamares", "branding", "elto", "icon.png")
                with open(png, "rb") as image:
                    self.assertEqual(image.read(8), b"\x89PNG\r\n\x1a\n")
                with open(os.path.join(ROOT, "iso-clean", "build.sh")) as build:
                    self.assertIn("$CC/branding/elto/icon.png $P/airootfs/usr/share/icons/hicolor/128x128/apps/elto-install.png", build.read())
            elif p == os.path.join(ROOT, "elto-discovery", "store", "elto-discovery.desktop"):
                self.assertEqual(icon, "elto-logo")
                png = os.path.join(ROOT, "elto-core", "identity", "elto-logo.png")
                with open(png, "rb") as image:
                    self.assertEqual(image.read(8), b"\x89PNG\r\n\x1a\n")
                with open(os.path.join(ROOT, "elto-core", "install.sh")) as installer:
                    self.assertIn('"$C/identity/elto-logo.png" /usr/share/icons/hicolor/256x256/apps/elto-logo.png', installer.read())
            else:
                self.assertTrue(os.path.isfile(os.path.join(ICONS, icon + ".svg")), "%s: icons/apps/%s.svg missing" % (p, icon))
        self.assertGreaterEqual(seen, 7)

    def test_svgs_are_clean_and_on_palette(self):
        names = [f for f in os.listdir(ICONS) if f.endswith(".svg")]
        self.assertGreaterEqual(len(names), 7)
        for n in names:
            text = open(os.path.join(ICONS, n)).read()
            root = ET.fromstring(text)
            self.assertTrue(root.tag.endswith("svg"), n)
            self.assertEqual(root.get("viewBox"), "0 0 128 128", n)
            self.assertNotIn("<script", text)
            self.assertNotRegex(text, r"(xlink:href|href=|url\()", n)
            self.assertLess(len(text), 6000, n)
            used = {c.lower() for c in re.findall(r"#[0-9a-fA-F]{6}", text)}
            self.assertTrue(used <= ALLOWED, "%s uses colors outside the palette: %s" % (n, used - ALLOWED))

    def test_generated_files_are_fresh(self):
        before = {f: open(os.path.join(ICONS, f)).read() for f in os.listdir(ICONS) if f.endswith(".svg")}
        subprocess.run([sys.executable, os.path.join(ICONS, "gen.py")], check=True, capture_output=True)
        after = {f: open(os.path.join(ICONS, f)).read() for f in os.listdir(ICONS) if f.endswith(".svg")}
        self.assertEqual(before, after)

    def test_packaging_installs_icons_to_hicolor(self):
        pk = open(os.path.join(ROOT, "packaging", "arch", "PKGBUILD")).read()
        self.assertIn("icons/apps/*.svg", pk)
        self.assertIn("usr/share/icons/hicolor/scalable/apps", pk)
        self.assertIn("elto-worlds.desktop", pk)
        self.assertIn("usr/share/pixmaps", pk)   # freedesktop fallback when hicolor lookup fails
        inst = open(os.path.join(ROOT, "session", "install.sh")).read()
        self.assertIn("/usr/share/icons/hicolor/scalable/apps", inst)
        self.assertIn("/usr/share/pixmaps", inst)
        lists = open(os.path.join(ROOT, "elto-packages", "lists", "10-session.packages")).read()
        self.assertRegex(lists, r"(?m)^hicolor-icon-theme\b")


if __name__ == "__main__":
    unittest.main()
