#!/usr/bin/env python3
"""Sandbox test for panel-widgets/elto-sysstats.py: it prints one JSON object per tick with the documented keys,
percentages stay in range, and it never writes anything outside stdout."""
import json
import os
import subprocess
import sys
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
HELPER = os.path.join(HERE, "..", "..", "panel-widgets", "elto-sysstats.py")
KEYS = {"cpu", "cores", "model", "temp", "memUsed", "memTotal", "memPct", "netDown", "netUp",
        "diskRead", "diskWrite", "diskUsed", "diskTotal", "uptime"}


class SysStatsTest(unittest.TestCase):
    def test_two_ticks(self):
        p = subprocess.Popen([sys.executable, HELPER, "0.5"], stdout=subprocess.PIPE,
                             stderr=subprocess.PIPE, text=True)
        try:
            rows = [json.loads(p.stdout.readline()) for _ in range(2)]
        finally:
            p.kill()
            p.wait()
            err = p.stderr.read()
            p.stdout.close()
            p.stderr.close()
        self.assertEqual(err, "")
        for r in rows:
            self.assertEqual(set(r), KEYS)
            if r["cpu"] is not None:
                self.assertTrue(0 <= r["cpu"] <= 100)
            if r["memPct"] is not None:
                self.assertTrue(0 <= r["memPct"] <= 100)
            for k in ("netDown", "netUp", "diskRead", "diskWrite"):
                self.assertTrue(r[k] is None or r[k] >= 0)


if __name__ == "__main__":
    unittest.main()
