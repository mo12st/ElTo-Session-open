#!/usr/bin/env python3
"""System numbers for the top bar pills and the desktop monitor card: one JSON line per second.

Local, read-only, no network, no root, standard library only. Sources: /proc/stat, /proc/cpuinfo,
/proc/meminfo, /proc/net/dev, /proc/diskstats, /proc/uptime, /sys/class/thermal, /sys/class/hwmon
and statvfs on /. A value that cannot be read is null (the shell shows "n/a"); nothing is printed
to stderr per tick. Ends quietly when its stdout closes.

    elto-sysstats.py [interval_seconds]     default 1
"""
import json
import os
import re
import sys
import time

WHOLE_DISK = re.compile(r"^(sd[a-z]+|vd[a-z]+|xvd[a-z]+|nvme\d+n\d+|mmcblk\d+|hd[a-z]+)$")


def read(path):
    try:
        with open(path) as f:
            return f.read()
    except OSError:
        return None


def cpu_times():
    t = read("/proc/stat")
    if not t:
        return None
    p = t.split("\n", 1)[0].split()[1:]
    v = [int(x) for x in p[:8]]
    idle = v[3] + v[4]
    return idle, sum(v)


def cpu_info():
    t = read("/proc/cpuinfo") or ""
    model = ""
    n = 0
    for line in t.split("\n"):
        if line.startswith("processor"):
            n += 1
        elif line.startswith("model name") and not model:
            model = line.split(":", 1)[1].strip()
    return model, n


def temperature():
    base = "/sys/class/thermal"
    try:
        zones = sorted(d for d in os.listdir(base) if d.startswith("thermal_zone"))
    except OSError:
        zones = []
    for z in zones:
        if (read("%s/%s/type" % (base, z)) or "").strip() == "x86_pkg_temp":
            v = read("%s/%s/temp" % (base, z))
            if v and v.strip().lstrip("-").isdigit():
                return int(v) / 1000.0
    for z in zones[:1]:
        v = read("%s/%s/temp" % (base, z))
        if v and v.strip().lstrip("-").isdigit():
            return int(v) / 1000.0
    try:
        for h in sorted(os.listdir("/sys/class/hwmon")):
            v = read("/sys/class/hwmon/%s/temp1_input" % h)
            if v and v.strip().lstrip("-").isdigit():
                return int(v) / 1000.0
    except OSError:
        pass
    return None


def memory():
    t = read("/proc/meminfo")
    if not t:
        return None, None
    d = {}
    for line in t.split("\n"):
        p = line.split()
        if len(p) >= 2 and p[1].isdigit():
            d[p[0].rstrip(":")] = int(p[1]) * 1024
    total = d.get("MemTotal")
    avail = d.get("MemAvailable")
    if not total or avail is None:
        return None, None
    return total - avail, total


def net_bytes():
    t = read("/proc/net/dev")
    if not t:
        return None
    rx = tx = 0
    for line in t.split("\n")[2:]:
        if ":" not in line:
            continue
        name, rest = line.split(":", 1)
        if name.strip() == "lo":
            continue
        f = rest.split()
        if len(f) >= 9:
            rx += int(f[0])
            tx += int(f[8])
    return rx, tx


def root_disk():
    """Base name of the block device under /, e.g. vda1; None when it cannot be told."""
    t = read("/proc/self/mountinfo")
    for line in (t or "").split("\n"):
        f = line.split()
        if len(f) > 9 and f[4] == "/" and "-" in f:
            src = f[f.index("-") + 2]
            if src.startswith("/dev/"):
                return os.path.basename(os.path.realpath(src))
    return None


def disk_sectors(root):
    t = read("/proc/diskstats")
    if not t:
        return None
    rd = wr = 0
    found = False
    for line in t.split("\n"):
        f = line.split()
        if len(f) < 10:
            continue
        name = f[2]
        if (root and name == root) or (not root and WHOLE_DISK.match(name)):
            rd += int(f[5])
            wr += int(f[9])
            found = True
    return (rd * 512, wr * 512) if found else None


def disk_usage():
    try:
        s = os.statvfs("/")
        return (s.f_blocks - s.f_bfree) * s.f_frsize, s.f_blocks * s.f_frsize
    except OSError:
        return None, None


def uptime():
    t = read("/proc/uptime")
    try:
        return int(float(t.split()[0]))
    except (AttributeError, ValueError, IndexError):
        return None


def rate(now, before, dt):
    if now is None or before is None or dt <= 0:
        return None
    return max(0, int((now - before) / dt))


def main():
    iv = 1.0
    if len(sys.argv) > 1:
        try:
            iv = max(0.5, min(10.0, float(sys.argv[1])))
        except ValueError:
            pass
    model, cores = cpu_info()
    root = root_disk()
    prev_cpu = cpu_times()
    prev_net = net_bytes()
    prev_dsk = disk_sectors(root)
    prev_t = time.monotonic()
    du = disk_usage()
    last_du = time.monotonic()
    while True:
        time.sleep(iv)
        now = time.monotonic()
        dt = now - prev_t
        prev_t = now
        c = cpu_times()
        pct = None
        if c and prev_cpu and c[1] > prev_cpu[1]:
            pct = round(100.0 * (1 - (c[0] - prev_cpu[0]) / (c[1] - prev_cpu[1])), 1)
        prev_cpu = c
        n = net_bytes()
        down = rate(n[0] if n else None, prev_net[0] if prev_net else None, dt)
        up = rate(n[1] if n else None, prev_net[1] if prev_net else None, dt)
        prev_net = n
        d = disk_sectors(root)
        dr = rate(d[0] if d else None, prev_dsk[0] if prev_dsk else None, dt)
        dw = rate(d[1] if d else None, prev_dsk[1] if prev_dsk else None, dt)
        prev_dsk = d
        used, total = memory()
        if now - last_du >= 60:
            du = disk_usage()
            last_du = now
        temp = temperature()
        out = {
            "cpu": pct, "cores": cores, "model": model,
            "temp": None if temp is None else round(temp, 1),
            "memUsed": used, "memTotal": total,
            "memPct": None if not total else round(100.0 * used / total, 1),
            "netDown": down, "netUp": up, "diskRead": dr, "diskWrite": dw,
            "diskUsed": du[0], "diskTotal": du[1], "uptime": uptime(),
        }
        try:
            sys.stdout.write(json.dumps(out) + "\n")
            sys.stdout.flush()
        except (BrokenPipeError, OSError):
            return


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        pass
