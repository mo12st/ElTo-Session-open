# Settings status (catalogue Cheap tier, integrated into ElTo Control > System)

Source: the Windows settings catalogue (public Microsoft documentation and observable use, behaviour only, no Microsoft code or assets).
One data file, `settings-map.json`, drives the System page. Each row opens a real KDE settings module with `kcmshell6`.

Levels: L0 = written, L1 = package metadata or static check, L2 = ran in a QEMU VM (not hardware), L3 = real hardware.
The per-row VM result is filled in from the VM run named below. Until then every row is L1 at best.

Rows not built, on purpose (no working backend in the ElTo session): per-app notification settings (the shell's own notification server
ignores them), power and battery timeouts (needs powerdevil running in the session), Plasma panel / task manager / tray items (ElTo has
its own shell), cloud sync (excluded by the free-only rule).

## Result, run 46569073632 (L2, cloud-image VM, not the ISO, not hardware)
- System page lists 24 rows in the real ElTo session; each Open launches its kcmshell6 module. 24/24 module windows opened (alive check) and screenshots taken.
- Dropped: kcm_updates (plugin not found).
- Known gaps: KDE windows use Breeze colours (no ElTo scheme yet); Sound KCM shows "Connection lost" because the VM has no audio server; Region shows locale C in the VM; Wi-Fi/Bluetooth/printers have no hardware in the VM (UNVERIFIED).
- ISO proof (size, session list, autostart): pending iso.yml run.
