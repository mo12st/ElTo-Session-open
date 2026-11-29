#!/bin/bash
# Checks elto.json is sane. Does NOT run an install.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
JSON="$HERE/elto.json"

python3 - "$JSON" <<'PY'
import json, sys
path = sys.argv[1]
raw = open(path).read()
cfg = json.loads(raw)  # fails on invalid JSON

required = ["audio_config", "bootloader_config", "hostname", "kernels",
            "locale_config", "timezone", "packages", "custom_commands"]
missing = [k for k in required if k not in cfg]
if missing:
    sys.exit("missing keys: " + ", ".join(missing))

known_bootloaders = {"No bootloader", "Systemd-boot", "Grub", "Efistub", "Limine", "Refind"}
bl = cfg["bootloader_config"]["bootloader"]
if bl not in known_bootloaders:
    sys.exit(f"unknown bootloader value: {bl!r} (source-verified values: {sorted(known_bootloaders)})")

if cfg["hostname"] != "elto":
    sys.exit("hostname must be elto (ElTo Core identity)")

allowed_paths = ("elto-packages/install.sh", "elto-core/install.sh", "session/install.sh")
for cmd in cfg["custom_commands"]:
    if "/tmp/elto/" in cmd and not any(p in cmd for p in allowed_paths):
        sys.exit(f"custom command references unexpected repo path: {cmd}")

# disk and users must stay the user's choice
for forbidden in ("disk_config", "users", "root_enc_password"):
    if forbidden in cfg:
        sys.exit(f"{forbidden} must not be preseeded: the TUI must ask the user")

print(f"OK: valid preseed, bootloader={bl}, {len(cfg['custom_commands'])} post-install steps")
PY

if command -v archinstall >/dev/null; then
  echo "archinstall found: dry-run the preseed with:"
  echo "  archinstall --config $JSON --dry-run"
else
  echo "archinstall not on this system (expected: it runs on the live ISO)"
fi
