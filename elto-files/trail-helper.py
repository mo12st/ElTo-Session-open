#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 mo12st
# SPDX-License-Identifier: GPL-3.0-or-later
"""Trail helper: drive and folder facts as JSON, Eject, and file operations.
  trail-helper.py drives               -> JSON list of mounted drives with usage
  trail-helper.py counts P1 P2 ...     -> JSON {path: item_count}
  trail-helper.py eject /dev/sdX1      -> unmount and power off (udisksctl)
  trail-helper.py search ROOT QUERY    -> JSON list of {path, name, dir, size, mtime} matches
  trail-helper.py archive-list FILE    -> JSON {"ok": true, "entries": [{path, dir, size, mtime}]}
                                          zip/tar.* via python, 7z/rar via bsdtar (names only)
  trail-helper.py ops trash P ...      -> move to Trash (gio trash); never deletes permanently
  trail-helper.py ops copy SRC DSTDIR  -> copy into DSTDIR, unique name (gio copy)
  trail-helper.py ops move SRC DSTDIR  -> move into DSTDIR, unique name (gio move)
  trail-helper.py ops rename P NAME    -> rename in place (gio move); NAME must not collide
  trail-helper.py ops mkdir DIR NAME   -> create folder, unique name (gio mkdir)
  Every ops call prints one JSON line: {"ok": true, "dest": ...} or {"ok": false, "error": ...}.
"""
import json, os, shutil, subprocess, sys

FSNAME = {"btrfs": "Btrfs", "ext4": "ext4", "ext3": "ext3", "xfs": "XFS", "vfat": "FAT32",
          "exfat": "exFAT", "ntfs": "NTFS", "ntfs3": "NTFS", "f2fs": "F2FS"}
SKIP_MP = ("/boot", "/efi", "[SWAP]", "/var/lib", "/snap")

def pick_mount(mps):
    mps = [m for m in (mps or []) if m]
    if "/" in mps:
        return "/"
    for m in mps:
        if not m.startswith(SKIP_MP):
            return m
    return ""

def drives():
    out = subprocess.run(["lsblk", "-J", "-b", "-o",
        "NAME,PATH,PKNAME,LABEL,FSTYPE,MOUNTPOINTS,RM,TRAN,ROTA,TYPE"],
        capture_output=True, text=True, timeout=8).stdout
    devs = json.loads(out).get("blockdevices", [])
    flat, seen, res = [], set(), []
    def walk(d, parent):
        d["_parent"] = parent
        flat.append(d)
        for c in d.get("children") or []:
            walk(c, d)
    for d in devs:
        walk(d, None)
    for d in flat:
        if d.get("type") in ("loop", "rom") or not d.get("fstype"):
            continue
        mp = pick_mount(d.get("mountpoints"))
        if not mp or d["path"] in seen:
            continue
        seen.add(d["path"])
        top = d["_parent"] or d
        while top["_parent"]:
            top = top["_parent"]
        tran = (top.get("tran") or "")
        removable = tran == "usb" or str(top.get("rm")).lower() in ("1", "true")
        rota = str(top.get("rota")).lower() in ("1", "true")
        try:
            u = shutil.disk_usage(mp)
        except OSError:
            continue
        fs = FSNAME.get(d["fstype"], d["fstype"])
        if removable:
            kind = "USB drive, " + fs
        else:
            kind = ("Internal HDD, " if rota else "Internal SSD, ") + fs
        name = d.get("label") or ("System" if mp == "/" else os.path.basename(mp.rstrip("/")) or mp)
        res.append({"dev": d["path"], "disk": top["path"], "name": name, "kind": kind,
                    "mount": mp, "removable": removable, "total": u.total, "used": u.used,
                    "free": u.free})
    if not res:  # no block-device info (container, odd setup): show the root filesystem
        u = shutil.disk_usage("/")
        res.append({"dev": "", "disk": "", "name": "System", "kind": "Internal, root filesystem",
                    "mount": "/", "removable": False, "total": u.total, "used": u.used, "free": u.free})
    res.sort(key=lambda r: (r["mount"] != "/", r["removable"], r["name"]))
    return res

def count(p):
    try:
        return sum(1 for e in os.scandir(p) if not e.name.startswith("."))
    except OSError:
        return 0


def gio(*args):
    r = subprocess.run(["gio", *args], capture_output=True, text=True, timeout=600)
    if r.returncode != 0:
        raise RuntimeError((r.stderr or r.stdout).strip() or ("gio " + args[0] + " failed"))

def unique_path(dst_dir, name):
    cand = os.path.join(dst_dir, name)
    if not os.path.lexists(cand):
        return cand
    stem, ext = os.path.splitext(name)
    if os.path.isdir(cand) and not os.path.islink(cand):
        stem, ext = name, ""
    i = 2
    while os.path.lexists(os.path.join(dst_dir, "%s (%d)%s" % (stem, i, ext))):
        i += 1
    return os.path.join(dst_dir, "%s (%d)%s" % (stem, i, ext))

def clean_name(n):
    n = n.strip()
    if not n or n in (".", "..") or "/" in n or "\0" in n:
        raise ValueError("a name cannot be empty or contain /")
    return n

def ops(args):
    cmd = args[0] if args else ""
    try:
        if cmd == "trash" and len(args) >= 2:
            gio("trash", *args[1:])
            return {"ok": True}
        if cmd in ("copy", "move") and len(args) == 3:
            dst = unique_path(args[2], os.path.basename(args[1].rstrip("/")))
            gio(cmd, args[1], dst)
            return {"ok": True, "dest": dst}
        if cmd == "rename" and len(args) == 3:
            src = args[1].rstrip("/")
            new = clean_name(args[2])
            dst = os.path.join(os.path.dirname(src), new)
            if dst != src:
                if os.path.lexists(dst):
                    return {"ok": False, "error": "'" + new + "' already exists here"}
                gio("move", src, dst)
            return {"ok": True, "dest": dst}
        if cmd == "mkdir" and len(args) == 3:
            dst = unique_path(args[1], clean_name(args[2]))
            gio("mkdir", "-p", dst)
            return {"ok": True, "dest": dst}
    except (RuntimeError, ValueError, OSError) as e:
        return {"ok": False, "error": str(e)}
    return {"ok": False, "error": "unknown op"}


def search(root, query, limit=200):
    q = query.lower()
    out = []
    def walk():
        for dirpath, dirnames, filenames in os.walk(root, onerror=lambda e: None):
            dirnames[:] = sorted(d for d in dirnames if not d.startswith("."))
            for d in dirnames:
                if q in d.lower():
                    p = os.path.join(dirpath, d)
                    try:
                        st = os.lstat(p)
                        out.append({"path": p, "name": d, "dir": True, "size": 0, "mtime": int(st.st_mtime)})
                    except OSError:
                        pass
                    if len(out) >= limit:
                        return
            for f in sorted(filenames):
                if f.startswith(".") or q not in f.lower():
                    continue
                p = os.path.join(dirpath, f)
                try:
                    st = os.lstat(p)
                except OSError:
                    continue
                out.append({"path": p, "name": f, "dir": False, "size": st.st_size, "mtime": int(st.st_mtime)})
                if len(out) >= limit:
                    return
    walk()
    out.sort(key=lambda r: (not r["name"].lower().startswith(q), r["name"].lower()))
    return out[:limit]


ARCHIVE_EXTS = (".zip", ".tar", ".tar.gz", ".tgz", ".tar.xz", ".txz",
                ".tar.bz2", ".tbz2", ".tar.zst", ".7z", ".rar")

def is_archive(p):
    return p.lower().endswith(ARCHIVE_EXTS)

def archive_list(path):
    lower = path.lower()
    entries = []
    if lower.endswith(".zip"):
        import zipfile, datetime
        with zipfile.ZipFile(path) as z:
            for i in z.infolist():
                d = i.is_dir()
                entries.append({"path": i.filename.rstrip("/"), "dir": d, "size": 0 if d else i.file_size,
                                "mtime": int(datetime.datetime(*i.date_time).timestamp())})
    elif lower.endswith((".tar", ".tar.gz", ".tgz", ".tar.xz", ".txz", ".tar.bz2", ".tbz2", ".tar.zst")):
        import tarfile
        with tarfile.open(path) as t:
            for m in t.getmembers():
                entries.append({"path": m.name.rstrip("/"), "dir": m.isdir(),
                                "size": 0 if m.isdir() else m.size, "mtime": int(m.mtime)})
    else:
        # 7z, rar and friends: names only through libarchive's bsdtar
        r = subprocess.run(["bsdtar", "-tf", path], capture_output=True, text=True, timeout=120)
        if r.returncode != 0:
            return {"ok": False, "error": (r.stderr or r.stdout).strip() or "bsdtar failed"}
        for name in r.stdout.splitlines():
            name = name.rstrip("/")
            if name:
                entries.append({"path": name, "dir": False, "size": 0, "mtime": 0})
    return {"ok": True, "entries": entries}

def main():
    cmd = sys.argv[1] if len(sys.argv) > 1 else ""
    if cmd == "drives":
        fixture = os.environ.get("TRAIL_DRIVES_JSON")  # test fixture for screenshots
        if fixture:
            print(open(fixture).read())
        else:
            print(json.dumps(drives()))
    elif cmd == "counts":
        print(json.dumps({p: count(p) for p in sys.argv[2:]}))
    elif cmd == "archive-list" and len(sys.argv) == 3:
        try:
            print(json.dumps(archive_list(sys.argv[2])))
        except Exception as e:
            print(json.dumps({"ok": False, "error": str(e)}))
    elif cmd == "search" and len(sys.argv) == 4:
        print(json.dumps(search(sys.argv[2], sys.argv[3])))
    elif cmd == "ops":
        print(json.dumps(ops(sys.argv[2:])))
    elif cmd == "eject" and len(sys.argv) == 3 and sys.argv[2].startswith("/dev/"):
        dev = sys.argv[2]
        r = subprocess.run(["udisksctl", "unmount", "-b", dev], capture_output=True, text=True)
        if r.returncode != 0:
            print(json.dumps({"ok": False, "error": r.stderr.strip()})); return
        disk = dev.rstrip("0123456789")
        if disk.endswith("p"): disk = disk[:-1]
        subprocess.run(["udisksctl", "power-off", "-b", disk], capture_output=True, text=True)
        print(json.dumps({"ok": True}))
    else:
        sys.exit(2)

main()
