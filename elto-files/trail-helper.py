#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 mo12st
# SPDX-License-Identifier: GPL-3.0-or-later
"""Trail helper: drive and folder facts as JSON, Eject, and file operations.
  trail-helper.py drives               -> JSON list of mounted drives with usage
  trail-helper.py counts P1 P2 ...     -> JSON {path: item_count}
  trail-helper.py userdirs             -> JSON list of XDG user folders [{name, path}]
  trail-helper.py ls-dirs PATH         -> JSON list of subfolders of PATH, for the sidebar tree:
                                          [{name, hidden, kids, kidsAll}] where kids counts
                                          non-hidden subfolders and kidsAll counts all
  trail-helper.py eject /dev/sdX1      -> unmount and power off (udisksctl)
  trail-helper.py search ROOT QUERY    -> JSON list of {path, name, dir, size, mtime} matches
  trail-helper.py archive-list FILE    -> JSON {"ok": true, "entries": [{path, dir, size, mtime}],
                                          "singleFolder": bool, "subfolderName": str}
                                          zip/tar.* via python, 7z/rar via bsdtar (names only)
  trail-helper.py archive-extract ARCHIVE DESTDIR [--auto-subfolder] [INNER ...]
                                       -> extract into DESTDIR (optionally into a unique
                                          subfolder when the archive has many top-level
                                          entries, Ark's rule); never silently overwrites
  trail-helper.py archive-open ARCHIVE INNER
                                       -> extract one entry into the cache dir, print its path
  trail-helper.py archive-compress DEST SOURCE... [--password PWD]
                                       -> create DEST (zip/tar.*/7z) from SOURCEs; encryption
                                          for zip/7z only, like Ark. archive-list/extract/open
                                          take a trailing --password PWD for encrypted archives
  trail-helper.py ops trash P ...      -> move to Trash (gio trash); never deletes permanently
  trail-helper.py ops copy SRC DSTDIR  -> copy into DSTDIR, unique name (gio copy)
  trail-helper.py ops move SRC DSTDIR  -> move into DSTDIR, unique name (gio move)
  trail-helper.py ops rename P NAME    -> rename in place (gio move); NAME must not collide
  trail-helper.py ops mkdir DIR NAME   -> create folder, unique name (gio mkdir)
  trail-helper.py ops mkfile DIR NAME  -> create empty file, unique name
  Every ops call prints one JSON line: {"ok": true, "dest": ...} or {"ok": false, "error": ...}.
"""
import json, os, shutil, subprocess, sys, tempfile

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
    # lsblk may be unavailable in constrained or partially assembled sessions.
    # Keep the Drives view usable via the root-filesystem fallback below.
    try:
        proc = subprocess.run(
            ["lsblk", "-J", "-b", "-o",
             "NAME,PATH,PKNAME,LABEL,FSTYPE,MOUNTPOINTS,RM,TRAN,ROTA,TYPE"],
            capture_output=True, text=True, timeout=8, check=True)
        devs = json.loads(proc.stdout).get("blockdevices", [])
        if not isinstance(devs, list):
            devs = []
    except (OSError, subprocess.SubprocessError, json.JSONDecodeError, AttributeError):
        devs = []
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
        if d["path"] in seen:
            continue
        seen.add(d["path"])
        top = d["_parent"] or d
        while top["_parent"]:
            top = top["_parent"]
        tran = (top.get("tran") or "")
        removable = tran == "usb" or str(top.get("rm")).lower() in ("1", "true")
        rota = str(top.get("rota")).lower() in ("1", "true")
        try:
            u = shutil.disk_usage(mp) if mp else None
        except OSError:
            continue
        fs = FSNAME.get(d["fstype"], d["fstype"])
        if removable:
            kind = "USB drive, " + fs
        else:
            kind = ("Internal HDD, " if rota else "Internal SSD, ") + fs
        name = d.get("label") or ("System" if mp == "/" else os.path.basename(mp.rstrip("/")) if mp else d["path"].split("/")[-1])
        res.append({"dev": d["path"], "disk": top["path"], "name": name, "kind": kind,
                    "mount": mp, "removable": removable,
                    "total": u.total if u else 0, "used": u.used if u else 0,
                    "free": u.free if u else 0})
    if not res:  # no block-device info (container, odd setup): show the root filesystem
        u = shutil.disk_usage("/")
        res.append({"dev": "", "disk": "", "name": "System", "kind": "Internal, root filesystem",
                    "mount": "/", "removable": False, "total": u.total, "used": u.used, "free": u.free})
    res.sort(key=lambda r: (r["mount"] == "", r["mount"] != "/", r["removable"], r["name"]))
    return res

def userdirs():
    # XDG user dirs (freedesktop user-dirs.dirs), falling back to the usual names.
    wanted = [("XDG_DESKTOP_DIR", "Desktop"), ("XDG_DOCUMENTS_DIR", "Documents"),
              ("XDG_DOWNLOAD_DIR", "Downloads"), ("XDG_PICTURES_DIR", "Pictures"),
              ("XDG_MUSIC_DIR", "Music"), ("XDG_VIDEOS_DIR", "Videos")]
    conf = os.path.expanduser("~/.config/user-dirs.dirs")
    vals = {}
    try:
        for line in open(conf):
            line = line.strip()
            if line and not line.startswith("#") and "=" in line:
                k, v = line.split("=", 1)
                vals[k] = v.strip('"').replace("$HOME", os.path.expanduser("~"))
    except OSError:
        pass
    out = []
    for key, name in wanted:
        p = vals.get(key) or os.path.join(os.path.expanduser("~"), name)
        if os.path.isdir(p):
            out.append({"name": name, "path": p})
    return out

def count(p):
    try:
        return sum(1 for e in os.scandir(p) if not e.name.startswith("."))
    except OSError:
        return 0


def ls_dirs(path):
    def has_subdir(p, want_hidden):
        try:
            for c in os.scandir(p):
                try:
                    if c.is_dir(follow_symlinks=True) and (want_hidden or not c.name.startswith(".")):
                        return True
                except OSError:
                    continue
        except OSError:
            pass
        return False
    out = []
    try:
        entries = list(os.scandir(path))
    except OSError:
        return out
    for e in entries:
        try:
            if not e.is_dir(follow_symlinks=True):
                continue
            out.append({"name": e.name, "hidden": e.name.startswith("."),
                        "kids": has_subdir(e.path, False), "kidsAll": has_subdir(e.path, True)})
        except OSError:
            continue
    out.sort(key=lambda d: d["name"].lower())
    return out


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
            # Record the trash entry names so undo can restore exactly these
            # entries: gio uniquifies colliding payload names itself.
            info = os.path.join(trash_dir(), "info")
            before = set(os.listdir(info)) if os.path.isdir(info) else set()
            gio("trash", *args[1:])
            after = set(os.listdir(info)) if os.path.isdir(info) else set()
            names = sorted(n[:-10] for n in after - before if n.endswith(".trashinfo"))
            undo_record({"op": "trash", "names": names})
            return {"ok": True}
        if cmd in ("copy", "move") and len(args) >= 3:
            # One or more sources; the last argument is the destination folder.
            dst_dir = args[-1]
            dests, pairs = [], []
            for src in args[1:-1]:
                dst = unique_path(dst_dir, os.path.basename(src.rstrip("/")))
                gio(cmd, src, dst)
                dests.append(dst)
                pairs.append([src, dst])
            if cmd == "copy":
                undo_record({"op": "copy", "dests": dests})
            else:
                undo_record({"op": "move", "pairs": pairs})
            return {"ok": True, "dest": dests[-1]}
        if cmd == "rename" and len(args) == 3:
            src = args[1].rstrip("/")
            new = clean_name(args[2])
            dst = os.path.join(os.path.dirname(src), new)
            if dst != src:
                if os.path.lexists(dst):
                    return {"ok": False, "error": "'" + new + "' already exists here"}
                gio("move", src, dst)
                undo_record({"op": "rename", "pairs": [[src, dst]]})
            return {"ok": True, "dest": dst}
        if cmd == "mkdir" and len(args) == 3:
            dst = unique_path(args[1], clean_name(args[2]))
            gio("mkdir", "-p", dst)
            undo_record({"op": "mkdir", "dests": [dst]})
            return {"ok": True, "dest": dst}
        if cmd == "mount" and len(args) == 2 and args[1].startswith("/dev/"):
            r = subprocess.run(["udisksctl", "mount", "-b", args[1]], capture_output=True, text=True)
            if r.returncode != 0:
                return {"ok": False, "error": r.stderr.strip() or r.stdout.strip()}
            mp = ""
            words = r.stdout.strip().split()
            if " at " in r.stdout:
                mp = r.stdout.strip().split(" at ", 1)[1].rstrip(".")
            elif words:
                mp = words[-1].rstrip(".")
            return {"ok": True, "dest": mp}
        if cmd == "mkfile" and len(args) == 3:
            dst = unique_path(args[1], clean_name(args[2]))
            fd = os.open(dst, os.O_CREAT | os.O_EXCL | os.O_WRONLY, 0o644)
            os.close(fd)
            undo_record({"op": "mkfile", "dests": [dst]})
            return {"ok": True, "dest": dst}
    except (RuntimeError, ValueError, OSError) as e:
        return {"ok": False, "error": str(e)}
    return {"ok": False, "error": "unknown op"}


# Undo (Dolphin's Ctrl+Z): every op that changes files records its inverse here.
# Undoing a copy or a new file/folder moves the created thing to the Trash
# (Trail never deletes permanently); undoing a move or rename moves it back;
# undoing a trash restores the recorded trash entries to their original paths.
def undo_file():
    return os.path.expanduser("~/.cache/elto/trail-undo.json")

def undo_record(entry):
    try:
        stack = json.load(open(undo_file()))
    except Exception:
        stack = []
    stack.append(entry)
    stack = stack[-20:]
    os.makedirs(os.path.dirname(undo_file()), exist_ok=True)
    tmp = undo_file() + ".tmp"
    with open(tmp, "w") as f:
        json.dump(stack, f)
    os.replace(tmp, undo_file())

def undo():
    try:
        stack = json.load(open(undo_file()))
    except Exception:
        stack = []
    if not stack:
        return {"ok": False, "error": "Nothing to undo"}
    entry = stack.pop()
    tmp = undo_file() + ".tmp"
    with open(tmp, "w") as f:
        json.dump(stack, f)
    os.replace(tmp, undo_file())
    try:
        op = entry.get("op")
        if op == "trash":
            for n in entry.get("names", []):
                r = trash_restore(n)
                if not r.get("ok"):
                    raise RuntimeError(r.get("error", "restore failed"))
            what = "Restore from Trash"
        elif op in ("copy", "mkdir", "mkfile"):
            for d in entry.get("dests", []):
                if os.path.lexists(d):
                    gio("trash", d)
            what = {"copy": "Copy", "mkdir": "New folder", "mkfile": "New file"}[op]
        elif op in ("move", "rename"):
            for src, dst in entry.get("pairs", []):
                if os.path.lexists(dst) and not os.path.lexists(src):
                    gio("move", dst, src)
            what = "Move" if op == "move" else "Rename"
        else:
            return {"ok": False, "error": "Nothing to undo"}
        return {"ok": True, "what": "Undone: " + what}
    except (RuntimeError, ValueError, OSError) as e:
        return {"ok": False, "error": str(e)}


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

class WrongPassword(RuntimeError):
    pass

def _encrypted_error(msg):
    m = (msg or "").lower()
    return "password" in m or "encrypted" in m

def archive_list(path, password=None):
    lower = path.lower()
    entries = []
    encrypted = False
    if lower.endswith(".zip"):
        import zipfile, datetime
        with zipfile.ZipFile(path) as z:
            for i in z.infolist():
                d = i.is_dir()
                if i.flag_bits & 0x1:
                    encrypted = True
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
        cmd = ["bsdtar", "-tf", path]
        if password:
            cmd += ["--passphrase", password]
        r = subprocess.run(cmd, capture_output=True, text=True, timeout=120)
        if r.returncode != 0:
            err = (r.stderr or r.stdout).strip() or "bsdtar failed"
            out = {"ok": False, "error": err}
            if _encrypted_error(err):
                out["encrypted"] = True
                if password:
                    out["wrongPassword"] = True
            return out
        for name in r.stdout.splitlines():
            name = name.rstrip("/")
            if name:
                entries.append({"path": name, "dir": False, "size": 0, "mtime": 0})
    sub, single = subfolder_decision(entries, path)
    out = {"ok": True, "entries": entries, "singleFolder": single, "subfolderName": sub}
    if encrypted:
        out["encrypted"] = True
    return out


def complete_base_name(p):
    # Qt QFileInfo::completeBaseName: strip exactly one suffix.
    base = os.path.basename(p.rstrip("/"))
    stem, ext = os.path.splitext(base)
    return stem if ext else base

# Ported from KDE Ark's kerfuffle/jobs.cpp (LoadJob::onNewEntry,
# isSingleFolderArchive, subfolderName; SPDX-FileCopyrightText: 2007 Henrique Pinto,
# 2008-2009 Harald Hvaal, 2009-2012 Raphael Kubo da Costa, 2016 Vladyslav Batyrenko;
# BSD-2-Clause; license text in NOTICE). An archive whose entries all share one
# top-level base path is a "single folder archive" and extracts into that folder;
# anything else (and a one-file archive) extracts into a folder named after the
# archive's completeBaseName.
def subfolder_decision(entries, archive_name):
    files = dirs = 0
    base = None
    single = True
    for e in entries:
        if e["dir"]:
            dirs += 1
        else:
            files += 1
        p = e["path"]
        # RPM filenames have the ./ prefix, and "." would be detected as the
        # subfolder name, so we remove it.
        if p.startswith("./"):
            p = p[2:]
        idx = p.find("/")
        bp = p if idx < 0 else p[:idx]
        if base is None:
            base = bp
        elif base != bp:
            single = False
    if files == 1 and dirs == 0:
        single = False
    return (single and base) and base or complete_base_name(archive_name), single

def _extract_to_tmp(archive, tmp, inner, password=None):
    lower = archive.lower()
    if lower.endswith(".zip"):
        import zipfile
        pwd = password.encode() if password else None
        try:
            with zipfile.ZipFile(archive) as z:
                if inner:
                    prefixes = [p.rstrip("/") + "/" for p in inner]
                    for n in z.namelist():
                        if n.rstrip("/") in inner or any(n.startswith(p) for p in prefixes):
                            z.extract(n, tmp, pwd=pwd)
                else:
                    z.extractall(tmp, pwd=pwd)
        except RuntimeError as e:
            if "password" in str(e).lower():
                raise WrongPassword("That password did not work")
            raise
    elif lower.endswith((".tar", ".tar.gz", ".tgz", ".tar.xz", ".txz", ".tar.bz2", ".tbz2", ".tar.zst")):
        import tarfile
        with tarfile.open(archive) as t:
            if inner:
                prefixes = [p.rstrip("/") + "/" for p in inner]
                members = [m for m in t.getmembers()
                           if m.name.rstrip("/") in inner or any(m.name.startswith(p) for p in prefixes)]
                t.extractall(tmp, members=members, filter="data")
            else:
                t.extractall(tmp, filter="data")
    else:
        cmd = ["bsdtar", "-xf", archive, "-C", tmp] + list(inner)
        if password:
            cmd += ["--passphrase", password]
        r = subprocess.run(cmd, capture_output=True, text=True, timeout=600)
        if r.returncode != 0:
            err = (r.stderr or r.stdout).strip() or "bsdtar failed"
            if _encrypted_error(err):
                raise WrongPassword("That password did not work")
            raise RuntimeError(err)

def archive_extract(archive, dest, inner, auto_subfolder, password=None):
    target = dest
    if auto_subfolder and not inner:
        listing = archive_list(archive, password)
        if not listing.get("ok"):
            return listing
        sub, single = subfolder_decision(listing["entries"], archive)
        if not single:
            target = unique_path(dest, sub)
            gio("mkdir", "-p", target)
    tmp = tempfile.mkdtemp(prefix="trail-extract-")
    try:
        _extract_to_tmp(archive, tmp, inner, password)
        moved = []
        for name in os.listdir(tmp):
            dst = unique_path(target, name)
            gio("move", os.path.join(tmp, name), dst)
            moved.append(dst)
        return {"ok": True, "dest": target, "moved": moved}
    except WrongPassword as e:
        return {"ok": False, "error": str(e), "wrongPassword": True}
    except (RuntimeError, OSError, ValueError) as e:
        return {"ok": False, "error": str(e)}
    finally:
        shutil.rmtree(tmp, ignore_errors=True)

def archive_open(archive, inner, password=None):
    cache = os.path.join(os.environ.get("XDG_CACHE_HOME") or os.path.expanduser("~/.cache"), "elto-trail")
    os.makedirs(cache, exist_ok=True)
    tmp = tempfile.mkdtemp(prefix="open-", dir=cache)
    try:
        _extract_to_tmp(archive, tmp, [inner], password)
    except WrongPassword as e:
        shutil.rmtree(tmp, ignore_errors=True)
        return {"ok": False, "error": str(e), "wrongPassword": True}
    except (RuntimeError, OSError, ValueError) as e:
        shutil.rmtree(tmp, ignore_errors=True)
        return {"ok": False, "error": str(e)}
    dest = os.path.join(tmp, inner.rstrip("/"))
    if not os.path.exists(dest):
        # flat archives or odd layouts: fall back to the first extracted file
        for dirpath, _dirnames, filenames in os.walk(tmp):
            if filenames:
                dest = os.path.join(dirpath, filenames[0])
                break
    return {"ok": True, "dest": dest}

def archive_compress(dest, sources, password=None):
    # Ported from Ark's AddToArchive job flow: Ark hands the selected files to a
    # kerfuffle AddJob whose entries are relative paths under a working directory,
    # and the cli7z/clizip plugins turn encryption on with -p (plus -mhe=on header
    # encryption for 7z). Here python does zip/tar.* itself and 7z is shelled out
    # to, matching Ark's own backend choices (kerfuffle, BSD-2-Clause; NOTICE).
    if not sources:
        return {"ok": False, "error": "nothing to compress"}
    lower = dest.lower()
    if os.path.exists(dest):
        return {"ok": False, "error": "'" + os.path.basename(dest) + "' already exists"}
    if password and not lower.endswith((".zip", ".7z")):
        return {"ok": False, "error": "password protection needs the zip or 7z format"}
    if password or lower.endswith(".7z"):
        cmd = ["7z", "a", "-t" + ("7z" if lower.endswith(".7z") else "zip"), dest] + list(sources)
        if password:
            cmd += ["-p" + password]
            if lower.endswith(".7z"):
                cmd += ["-mhe=on"]
        try:
            r = subprocess.run(cmd, capture_output=True, text=True, timeout=3600)
        except FileNotFoundError:
            return {"ok": False, "error": "7z is not installed on this system"}
        if r.returncode != 0:
            return {"ok": False, "error": (r.stderr or r.stdout).strip() or "7z failed"}
        return {"ok": True, "dest": dest}
    try:
        if lower.endswith(".zip"):
            import zipfile
            with zipfile.ZipFile(dest, "w", zipfile.ZIP_DEFLATED) as z:
                for src in sources:
                    if os.path.isdir(src):
                        for dirpath, dirnames, filenames in os.walk(src):
                            z.write(dirpath, os.path.relpath(dirpath, os.path.dirname(src)))
                            for f in filenames:
                                full = os.path.join(dirpath, f)
                                z.write(full, os.path.relpath(full, os.path.dirname(src)))
                    else:
                        z.write(src, os.path.basename(src))
        elif lower.endswith((".tar", ".tar.gz", ".tgz", ".tar.xz", ".txz", ".tar.bz2", ".tbz2")):
            import tarfile
            mode = {".tar": "w", ".tar.gz": "w:gz", ".tgz": "w:gz",
                    ".tar.xz": "w:xz", ".txz": "w:xz", ".tar.bz2": "w:bz2", ".tbz2": "w:bz2"}[
                next(e for e in (".tar.gz", ".tar.xz", ".tar.bz2", ".tgz", ".txz", ".tbz2", ".tar") if lower.endswith(e))]
            with tarfile.open(dest, mode) as t:
                for src in sources:
                    t.add(src, os.path.basename(src))
        else:
            return {"ok": False, "error": "unsupported archive format"}
    except (OSError, ValueError) as e:
        try:
            os.unlink(dest)
        except OSError:
            pass
        return {"ok": False, "error": str(e)}
    return {"ok": True, "dest": dest}

def trash_dir():
    return os.path.expanduser("~/.local/share/Trash")

def trash_ensure():
    # The Trash page must exist on disk before the folder model points at it:
    # a folder model aimed at a missing directory keeps showing the previous
    # folder, and the page then offers to "restore" files that were never
    # trashed. Opening Trash creates the freedesktop layout first, like Dolphin.
    for sub in ("files", "info"):
        os.makedirs(os.path.join(trash_dir(), sub), exist_ok=True)
    return {"ok": True}

def trash_list():
    # freedesktop Trash: files/ holds the payload, info/<name>.trashinfo the
    # original path and deletion date.
    info = os.path.join(trash_dir(), "info")
    out = []
    try:
        names = os.listdir(info)
    except OSError:
        return out
    for n in names:
        if not n.endswith(".trashinfo"):
            continue
        orig, when = "", ""
        try:
            for line in open(os.path.join(info, n)):
                if line.startswith("Path="):
                    orig = line[5:].strip()
                elif line.startswith("DeletionDate="):
                    when = line[13:].strip()
        except OSError:
            continue
        payload = os.path.join(trash_dir(), "files", n[:-10])
        out.append({"name": n[:-10], "path": orig.replace("%20", " "), "when": when,
                    "size": os.path.getsize(payload) if os.path.isfile(payload) else 0,
                    "dir": os.path.isdir(payload)})
    return out

def trash_restore(name):
    # Restore like Dolphin's Trash restore: move the payload back to the recorded
    # original path, never overwriting whatever sits there now, then drop the info.
    safe = os.path.basename(name)
    info = os.path.join(trash_dir(), "info", safe + ".trashinfo")
    payload = os.path.join(trash_dir(), "files", safe)
    orig = ""
    for line in open(info):
        if line.startswith("Path="):
            orig = line[5:].strip().replace("%20", " ")
    if not orig or not os.path.lexists(payload):
        return {"ok": False, "error": "trash entry is broken"}
    dst = unique_path(os.path.dirname(orig), os.path.basename(orig))
    gio("move", payload, dst)
    os.unlink(info)
    return {"ok": True, "dest": dst}

def trash_empty():
    # Dolphin asks first (the UI does); then empties both halves of the trash dir.
    for sub in ("files", "info"):
        d = os.path.join(trash_dir(), sub)
        try:
            for n in os.listdir(d):
                p = os.path.join(d, n)
                if os.path.isdir(p) and not os.path.islink(p):
                    shutil.rmtree(p)
                else:
                    os.unlink(p)
        except OSError:
            pass
    return {"ok": True}

def terminal(path):
    # Open Terminal Here: the session's terminal is foot; fall back to the
    # xdg terminal launcher, then xterm. All start in the current folder.
    import shutil as sh
    for argv in (["foot", "--working-directory", path],
                 ["xdg-terminal-exec"],
                 ["xterm"]):
        if sh.which(argv[0]):
            try:
                subprocess.Popen(argv, cwd=path)
                return {"ok": True}
            except OSError:
                continue
    return {"ok": False, "error": "no terminal emulator found"}

def main():
    cmd = sys.argv[1] if len(sys.argv) > 1 else ""
    if cmd == "drives":
        fixture = os.environ.get("TRAIL_DRIVES_JSON")  # test fixture for screenshots
        if fixture:
            print(open(fixture).read())
        else:
            print(json.dumps(drives()))
    elif cmd == "userdirs":
        print(json.dumps(userdirs()))
    elif cmd == "counts":
        print(json.dumps({p: count(p) for p in sys.argv[2:]}))
    elif cmd == "ls-dirs" and len(sys.argv) == 3 and sys.argv[2].startswith("/"):
        print(json.dumps(ls_dirs(sys.argv[2])))
    elif cmd == "isdir" and len(sys.argv) == 3 and sys.argv[2].startswith("/"):
        print(json.dumps(os.path.isdir(sys.argv[2])))
    elif cmd == "archive-list" and len(sys.argv) >= 3:
        password = None
        rest = sys.argv[3:]
        if rest[:1] == ["--password"]:
            password = rest[1]
        try:
            print(json.dumps(archive_list(sys.argv[2], password)))
        except Exception as e:
            print(json.dumps({"ok": False, "error": str(e)}))
    elif cmd == "archive-extract" and len(sys.argv) >= 4:
        auto = "--auto-subfolder" in sys.argv[4:]
        password = None
        rest = [a for a in sys.argv[4:] if a != "--auto-subfolder"]
        if "--password" in rest:
            i = rest.index("--password")
            password = rest[i + 1]
            rest = rest[:i]
        print(json.dumps(archive_extract(sys.argv[2], sys.argv[3], rest, auto, password)))
    elif cmd == "archive-open" and len(sys.argv) >= 4:
        password = None
        rest = sys.argv[4:]
        if rest[:1] == ["--password"]:
            password = rest[1]
        print(json.dumps(archive_open(sys.argv[2], sys.argv[3], password)))
    elif cmd == "archive-compress" and len(sys.argv) >= 4:
        password = None
        rest = sys.argv[3:]
        if "--password" in rest:
            i = rest.index("--password")
            password = rest[i + 1]
            rest = rest[:i] + rest[i + 2:]
        print(json.dumps(archive_compress(sys.argv[2], rest, password)))
    elif cmd == "search" and len(sys.argv) == 4:
        print(json.dumps(search(sys.argv[2], sys.argv[3])))
    elif cmd == "trash-list":
        print(json.dumps(trash_list()))
    elif cmd == "trash-ensure":
        print(json.dumps(trash_ensure()))
    elif cmd == "trash-restore" and len(sys.argv) == 3:
        print(json.dumps(trash_restore(sys.argv[2])))
    elif cmd == "trash-empty":
        print(json.dumps(trash_empty()))
    elif cmd == "terminal" and len(sys.argv) == 3:
        print(json.dumps(terminal(sys.argv[2])))
    elif cmd == "ops":
        print(json.dumps(ops(sys.argv[2:])))
    elif cmd == "undo":
        print(json.dumps(undo()))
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
