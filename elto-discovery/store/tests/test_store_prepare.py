#!/usr/bin/env python3
"""Tests for elto-discovery/store/store-prepare.sh against a stub flatpak.

Verifies our own logic only: remote-add retry with the verified_floss subset,
appstream prefetch gated to once a day, quiet failure when offline, and no
crash when flatpak is absent. It does NOT verify real flatpak behavior; that
is the VM test's job.

Run: python3 elto-discovery/store/tests/test_store_prepare.py
Exit 0 = all passed.
"""

import os
import stat
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
SCRIPT = os.path.join(HERE, "..", "store-prepare.sh")

STUB = r"""#!/bin/bash
echo "$*" >>"$FLATPAK_CALLS"
case "$1 $2" in
  "remotes --columns=name")
    if [ "${FLATPAK_HAVE_REMOTE:-0}" = 1 ] || [ -e "$FLATPAK_CALLS.remote" ]; then echo flathub; fi
    exit 0 ;;
esac
case "$1" in
  remote-add) if [ "${FLATPAK_MODE:-ok}" = ok ]; then touch "$FLATPAK_CALLS.remote"; exit 0; else exit 1; fi ;;
  update)     [ "${FLATPAK_MODE:-ok}" = ok ] && exit 0 || exit 1 ;;
esac
exit 0
"""


def run(tmp, env_extra):
    bindir = os.path.join(tmp, "bin")
    os.makedirs(bindir, exist_ok=True)
    stub = os.path.join(bindir, "flatpak")
    if env_extra.pop("no_flatpak", False):
        if os.path.exists(stub):
            os.unlink(stub)
    else:
        with open(stub, "w") as f:
            f.write(STUB)
        os.chmod(stub, os.stat(stub).st_mode | stat.S_IEXEC)
    calls = os.path.join(tmp, "calls.log")
    open(calls, "w").close()
    env = dict(os.environ)
    env["PATH"] = bindir + ":/usr/bin:/bin"
    env["HOME"] = tmp
    env["XDG_STATE_HOME"] = os.path.join(tmp, "state")
    env["FLATPAK_CALLS"] = calls
    env["STORE_PREPARE_RETRY_DELAY"] = "0"
    env.update({k: str(v) for k, v in env_extra.items()})
    proc = subprocess.run(["bash", SCRIPT], env=env, capture_output=True, text=True, timeout=120)
    return proc, open(calls).read(), os.path.join(tmp, "state", "elto")


def calls_into(text):
    return [line for line in text.splitlines() if line.strip()]


def main():
    failures = []

    def check(name, cond, detail=""):
        if not cond:
            failures.append(f"{name}: {detail}")

    # 1. no remote: add with the subset, then prefetch metadata
    with tempfile.TemporaryDirectory() as tmp:
        proc, calls, state = run(tmp, {"FLATPAK_MODE": "ok"})
        lines = calls_into(calls)
        check("exit 0", proc.returncode == 0, proc.stderr)
        check("remote-add called", any("remote-add --if-not-exists --subset=verified_floss flathub" in l for l in lines), lines)
        check("appstream prefetch", any(l.startswith("update --appstream") for l in lines), lines)
        check("stamp written", os.path.exists(os.path.join(state, "store-appstream.stamp")))

    # 2. remote already there: no remote-add, still prefetch
    with tempfile.TemporaryDirectory() as tmp:
        proc, calls, _ = run(tmp, {"FLATPAK_MODE": "ok", "FLATPAK_HAVE_REMOTE": 1})
        lines = calls_into(calls)
        check("no remote-add when present", not any("remote-add" in l for l in lines), lines)
        check("prefetch when present", any(l.startswith("update --appstream") for l in lines), lines)

    # 3. offline: quiet, exit 0, no stamp, failure logged
    with tempfile.TemporaryDirectory() as tmp:
        proc, calls, state = run(tmp, {"FLATPAK_MODE": "fail"})
        check("offline exit 0", proc.returncode == 0, proc.stderr)
        check("offline no stamp", not os.path.exists(os.path.join(state, "store-appstream.stamp")))
        log = os.path.join(state, "store-prepare.log")
        text = open(log).read() if os.path.exists(log) else ""
        check("offline logged", "remote-add failed" in text, text)

    # 4. fresh stamp: no prefetch
    with tempfile.TemporaryDirectory() as tmp:
        state = os.path.join(tmp, "state", "elto")
        os.makedirs(state)
        stamp = os.path.join(state, "store-appstream.stamp")
        open(stamp, "w").close()
        proc, calls, _ = run(tmp, {"FLATPAK_MODE": "ok", "FLATPAK_HAVE_REMOTE": 1})
        lines = calls_into(calls)
        check("no prefetch within a day", not any(l.startswith("update --appstream") for l in lines), lines)

    # 5. flatpak absent: no crash, nothing created
    with tempfile.TemporaryDirectory() as tmp:
        proc, calls, state = run(tmp, {"no_flatpak": True})
        check("absent exit 0", proc.returncode == 0, proc.stderr)
        check("absent no calls", calls_into(calls) == [], calls)

    if failures:
        print("FAILED")
        for f in failures:
            print(" -", f)
        return 1
    print("all store-prepare tests passed")
    return 0


if __name__ == "__main__":
    sys.exit(main())
