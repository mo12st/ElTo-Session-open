#!/usr/bin/env python3
"""Tests for elto-wallpaper-engine with a fake linux-wallpaperengine on PATH (hermetic, L1)."""
import json
import os
import subprocess
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
SCRIPT = os.path.join(HERE, "..", "elto-wallpaper-engine")


class EngineTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        r = self.tmp.name
        self.bindir = os.path.join(r, "bin")
        os.makedirs(self.bindir)
        self.log = os.path.join(r, "args.txt")
        self.wp = os.path.join(r, "cfg", "elto", "wallpapers")
        os.makedirs(self.wp)
        self.env = {"PATH": "/usr/bin:/bin", "HOME": r, "XDG_CONFIG_HOME": os.path.join(r, "cfg")}

    def tearDown(self):
        self.tmp.cleanup()

    def fake_engine(self):
        p = os.path.join(self.bindir, "linux-wallpaperengine")
        with open(p, "w") as f:
            f.write('#!/bin/sh\nprintf "%%s\\n" "$@" > %s\n' % self.log)
        os.chmod(p, 0o755)
        self.env["PATH"] = self.bindir + ":" + self.env["PATH"]

    def project(self, name, typ):
        d = os.path.join(self.wp, name)
        os.makedirs(d)
        with open(os.path.join(d, "project.json"), "w") as f:
            json.dump({"type": typ, "file": "scene.pkg"}, f)
        return d

    def run_script(self, *args):
        return subprocess.run(["sh", SCRIPT] + list(args), capture_output=True, text=True, env=self.env)

    def test_status_without_tool(self):
        out = json.loads(self.run_script("status").stdout)
        self.assertFalse(out["installed"])
        self.assertFalse(out["assets"])

    def test_run_without_tool_fails_cleanly(self):
        self.project("Rain", "scene")
        p = self.run_script("run", "Rain", "DP-1")
        self.assertEqual(p.returncode, 127)

    def test_run_scene_passes_flags(self):
        self.fake_engine()
        d = self.project("Rain", "Scene")
        p = self.run_script("run", "Rain", "DP-1")
        self.assertEqual(p.returncode, 0, p.stderr)
        args = open(self.log).read().split()
        self.assertEqual(args[:4], ["--screen-root", "DP-1", "--fps", "30"])
        self.assertEqual(args[-1], d)
        self.assertIn("--silent", args)   # muted by default
        self.assertEqual(self.run_script("run", "Rain", "DP-1", "audio").returncode, 0)
        self.assertNotIn("--silent", open(self.log).read().split())

    def test_silent_and_assets_flags(self):
        self.fake_engine()
        self.project("Web1", "web")
        assets = os.path.join(self.tmp.name, "assets")
        os.makedirs(assets)
        self.env.update({"ELTO_WE_ASSETS": assets})
        self.assertTrue(json.loads(self.run_script("status").stdout)["assets"])
        self.assertEqual(self.run_script("run", "Web1", "DP-1").returncode, 0)
        args = open(self.log).read().split()
        self.assertIn("--silent", args)
        self.assertIn(assets, args)

    def test_video_type_and_bad_names_refused(self):
        self.fake_engine()
        self.project("Vid", "video")
        self.assertEqual(self.run_script("run", "Vid", "DP-1").returncode, 2)
        self.assertEqual(self.run_script("run", "../x", "DP-1").returncode, 2)
        self.assertEqual(self.run_script("run", ".hid", "DP-1").returncode, 2)
        self.project("Ok", "scene")
        self.assertEqual(self.run_script("run", "Ok", "--evil").returncode, 2)
        self.assertEqual(self.run_script("run", "Missing", "DP-1").returncode, 2)

    def test_both_install_paths_ship_the_script(self):
        root = os.path.normpath(os.path.join(HERE, "..", ".."))
        for rel in ("session/install.sh", "packaging/arch/PKGBUILD"):
            text = open(os.path.join(root, rel)).read()
            self.assertRegex(text, r'cp -r "\$R/elto-worlds"', rel)
        self.assertTrue(os.access(SCRIPT, os.X_OK))


if __name__ == "__main__":
    unittest.main()
