# ElTo Settings: Phase 1 native pages, specification

**v3.1, reconciled against the studies and the build's own settings map.** Supersedes v3, v2.1 and v1
completely; same path, replace it. Section 14 is the reconciliation against `settings-map.json` on
`cheap/settings-catalogue`: every map row and where it lands here, every row here the map does not
carry, a buildability verdict for all 43 kcm rows, and the Arabic label differences. v3.1 applies
the Arabic label decisions in 14.4 and writes them into the row tables.
v2.1 applied three scope calls: Home is Phase 1 and is specified in full, Privacy and security stays
planned, Update and recovery stays planned, and the architecture reading in F1 is stated as the rule
rather than as a divergence.

**Status: specification only.** No page here is written, built or tested. Everything below is L0
(spec). The exceptions are the package and dependency facts, read live from the archlinux.org
package API on 2026-12-01, and the packages track's own verified resolution of them.

**Sources reconciled for v2**

1. `elto-windows-catalogue.md`, 131 behaviours, 61 settings across 10 Windows pages (Drive,
   modified 2026-12-01 13:30).
2. `ElTo-windows-macos-study-en.pdf`, 252 KB, sections 8 to 10 read in full (Drive, same day).
3. The four settings mockups (Home, System > Display, Privacy & security, integration).
4. This repository on main a78418c.

**Reconciled in v3:** the KDE coverage table turned out to be the build's own settings map,
`elto-control/settings-map.json` on `cheap/settings-catalogue` (PR #156, head 5c02912), 73 rows in
`categories` plus a 24-row legacy `groups` block that repeats ids from `categories`. Section 14 is
that reconciliation.

## 0. Changelog, v1 to v3

1. **Information architecture replaced.** v1 proposed ten flat pages. The catalogue and mockup 1 both
   use the Windows category set, so the sidebar is now Home, System, Bluetooth & devices, Network &
   internet, Personalization, Apps, Accounts, Time & language, Accessibility, Privacy & security,
   Update & recovery, About. The Phase 1 pages sit inside those categories as subpages. Categories
   with nothing built in Phase 1 are declared `planned` in the settings table and are not rendered.
2. **Row schema extended** to the mockup 4 table: `id`, `category`, `label en`, `label ar_EG`,
   `description` (the search box reads it), `type`, `default`, `backend`, `native or advanced`.
   v1 had no description and no native/advanced badge.
3. **Home page added.** It is the mockup's entry point and the catalogue's Home page, and v1 had no
   equivalent.
4. **Display narrowed to the mockup's six rows.** Resolution, Scale, Brightness, Night light,
   Low-effects mode, and Arrange displays behind an Advanced button. v1's HDR, ICC profile, rotation,
   primary-marking and night light schedule move to Advanced or Phase 2.
5. **Rows the catalogue has inside Phase 1 pages that v1 missed** are now in: low-effects mode,
   lock screen picture, fonts, taskbar mapping for the dock rows, pointer size and colour, colour
   filters, text size, formats, typing, device name and CPU/RAM on About.
6. **Shortcuts reconciled** with the catalogue's 19 entries, with owner and Phase 1 status for each.
7. **Package section corrected** against the packages track's verified result: `pipewire-audio` and
   `xdg-utils` are already transitive, `xkeyboard-config` is a hard dependency of `libxkbcommon`, and
   `kscreen` is clean. v1's claims that those three needed adding are withdrawn.
8. **Every conflict is flagged in section 1**, not merged silently.
9. **v2.1, scope calls.** Home is Phase 1 and is specified in full (section 4). Privacy and security
   and Update and recovery stay `planned`. F1 now states the native-build rule instead of calling it
   a divergence; only rows that genuinely need a Plasma module are flagged.
10. **v3, reconciliation with the build's settings map.** 28 of the map's 73 rows are covered here,
    11 partially, 34 absent. Of those 34, 19 are the map's own `planned`, `info` or all-panels rows and
    15 are kcm rows outside Phase 1. 37 setting-level rows here have no map row and are listed for
    adding. All 43 kcm rows get a buildability verdict: 34 native, 3 partial, 4 need a package, 1
    needs a VM check, 1 blocked. Six Arabic labels differ between the map and the shipped `i18n.json`;
    nothing was overwritten.
11. **v3.1, labels decided and applied.** Shipped wording wins on pages that already exist, the map's
    wording wins for rows and pages that do not, and the dock is الدوك in both by explicit override.
    The row tables now carry the decided labels.

## 1. Conflicts and flags

**F1. The catalogue maps settings to Plasma modules; ElTo builds them natively.** It names plasma-pa,
plasma-nm, bluedevil, powerdevil, KAccess, kinfocenter, print-manager, Component Chooser and the
Autostart KCM. The architecture rule forbids anything that pulls the Plasma Shell, and powerdevil
verifiably depends on plasma-workspace. The rule applied here, confirmed by the coordinator: the
catalogue decides **which settings exist**, not which component provides them. Every row is built
natively on the backend under the module, pipewire and wpctl, NetworkManager and nmcli, BlueZ and
bluetoothctl, logind and UPower, kscreen-doctor, KWin config. The catalogue's module name stays in
the row's source column so the mapping back to Windows coverage is auditable. Where a single row
cannot be built without a Plasma module, that row is what gets flagged (F2, F3), never the page.

**F2. Sticky, toggle, filter and mouse keys.** Catalogue: KAccess, Cheap. KAccess ships in
plasma-workspace, which is blocked. Specified as a disabled row with the reason, which is the honest
form of the owner's third condition.

**F3. On-screen keyboard.** Catalogue: Maliit. `maliit-keyboard` is not in the Arch repos at all.
`plasma-keyboard` is, and its dependency list is clean of plasma-workspace. Divergence flagged.

**F4. Screen reader.** Catalogue: Orca, Mid. The packages track priced it at +27.2 MiB, the single
largest item in Phase 1. Kept, flagged.

**F5. Catalogue settings outside Phase 1.** Notifications, do not disturb, storage, multitasking,
clipboard, nearby sharing, optional features, recovery and troubleshooters, printers, mouse,
touchpad, AutoPlay, USB notifications, VPN, mobile hotspot, data usage, installed apps, the four
Accounts rows, speech, app permissions, device encryption, firewall, antivirus, update history,
pause updates, and the whole Gaming page. Section 9 lists each with a state and an owner, so the
gap is explicit and the sidebar can declare the category without inventing rows.

**F6. macOS study items that reach the settings surface**, all carried into this spec: elevation on
a separate surface that names the program (polkit-kde-agent, mockup 3); permission prompts at first
use with one place to review and reset (Privacy & security, Phase 2, drawn in mockup 3); a
low-effects mode offered on old GPUs (now a Display row); no polling (every row reads state from
D-Bus or a file watcher); staged updates with rollback (Update & recovery, Phase 2); and "most users
never open settings", which is why every row carries a sane default instead of an empty state.

**F7. KDE coverage table missing**, see the header.

## 2. One table drives everything

From mockup 4. A single `settings-map.json` is the source for the pages, the search results, the
deep links and the Home status list. Adding a setting is one row.

```
{ "id": "display.brightness",
  "category": "system", "page": "display",
  "label": {"en": "Brightness", "ar_EG": "السطوع"},
  "description": {"en": "Updates instantly", "ar_EG": "بيتغير على طول"},
  "type": "slider", "default": "system", "min": 1, "max": 100, "unit": "%",
  "backend": "brightnessctl", "kind": "native",
  "state": "phase1" }
```

- `type`: toggle, choice, select, slider, stepper, action, info, text, list, subpage.
- `kind`: `native` (an ElTo control, badge "Built in"), `advanced` (opens a deeper native view or, in
  rare cases, the KDE panel in place, badge "Advanced"), `portal` (portal-backed, badge "Portal"),
  `disabled` (shown with the reason, never a dead control).
- `state`: `phase1`, `planned`, `out`. Planned categories render nothing; out rows are documented but
  absent.
- Backends are read by event, never by a timer: D-Bus signals, file watchers, or one read per page
  open. The macOS study's polling ban applies to this window too.

## 3. Shared conventions

- Window: sidebar, a search field bound to Ctrl+K that searches `label` and `description` in both
  languages, and a page header. Reference layout from the mockups, 1280x780.
- Row anatomy: label 14 px, description 12 px muted, badge 11 px, control right-aligned. 1 px
  borders, radius 8, one accent colour from Theme tokens. No hex in page code.
- Changes apply instantly, no Apply button (macOS study, section 8). Display is the only exception:
  apply, then a 15-second keep-or-revert card, which is the Windows behaviour the catalogue
  documents for display changes and the only safe way to survive a wrong mode.
- Unavailable: a card with the reason and the fix. Missing package and stopped service are different
  cards.
- Errors: the tool's stderr inline under the row.
- i18n: every string in `settings-map.json` and `i18n.json` with `en` and `ar_EG`. Arabic is Egyptian
  colloquial in the register of the existing file (الشكل، الصوت، الشبكة، مفيش، دلوقتي، زي ما كان).
  Layout stays left-to-right, Arabic is words only.

## 4. Home

**State: Phase 1.** The entry point in the approved mockup, and the device card and category cards
already exist in the build, so this page is finished here rather than planned.

The catalogue's Home page and mockup 1: only what needs attention, no wall of options.

Page header: Home, `الرئيسية`. No controls of its own, every element is a link into a page below.

**Status cards**, generated from the settings table, two rows of four as the mockup lays them out.
Each card is a title, one state line, and one small link button.

| Card | ar_EG | State line | Link |
|---|---|---|---|
| Device | الجهاز | hostname, CPU, RAM, GPU | About |
| Network | الشبكة | network name and connected, or Off | Network > Wi-Fi |
| Bluetooth | Bluetooth | On with a paired count, or Off | Bluetooth |
| Sound | الصوت | output device and volume | Sound |
| Display | الشاشة | resolution and scale | Display |
| Night light | الإضاءة الليلية | On until a time, or Off | Display |
| Power | الطاقة | Plugged in or On battery | Power and session |
| Updates | التحديثات | Up to date, or N available | Update & recovery |

Card state comes from the same read the destination page does, at page open and on the backend's own
signal, never on a timer. A subsystem whose service is down shows its own state in the card and
links to the page that explains it; the card never shows a value it could not read.

**Needs attention**, a list generated from the same state. Heading `محتاج انتباه`.

| Condition | Line | Link | Action |
|---|---|---|---|
| A snapshot exists from before the last update | Last update can be undone | Update & recovery | Revert |
| An app holds a permission worth reviewing | N apps can read your location | Privacy and security | Review |
| No default browser is set | No browser is set as default | Default apps | Choose |
| Bluetooth is off but devices are paired | Paired devices cannot connect while Bluetooth is off | Bluetooth | Turn on |
| The system clock is not set automatically | Time is set by hand | Time and language | Turn on |

Each row is one sentence, one link and at most one action, as the mockup draws it. A row disappears
the moment its condition clears. No condition, no row, and the section is absent rather than empty.
Rows whose condition belongs to a `planned` page (the first two above) stay hidden until that page
exists, so Home never links to nothing.

## 5. System

### 5.1 Display

Placement: System > Display. Backend: `kscreen-doctor` (package `kscreen`), KWin's Night Color keys,
`brightnessctl`. Six rows, exactly as the mockup draws them.

| id | en | ar_EG | description | type | default | backend | kind |
|---|---|---|---|---|---|---|---|
| display.resolution | Resolution | الدقة | Recommended for this screen | select | the output's preferred mode | `kscreen-doctor output.<name>.mode` | native |
| display.scale | Scale | التكبير | Size of text and apps | choice (100, 125, 150, 175, 200%) | 100% | `output.<name>.scale` | native |
| display.brightness | Brightness | السطوع | Updates instantly | slider 1 to 100% | current backlight | `brightnessctl set N%` | native |
| display.nightLight | Night light | الإضاءة الليلية | Warmer colours in the evening | toggle | off | KWin `NightColor` | native |
| display.lowEffects | Low-effects mode | وضع التأثيرات الخفيفة | Recommended on this GPU. No animation over 150 ms, no blur | toggle | on for the Core 2 Duo class | `kwinrc` effects | native |
| display.arrange | Arrange displays, mirror, rotate | ترتيب الشاشات، نسخ، لف | Multi-monitor layout | action | - | `kscreen-doctor` | advanced |

Related chips under the table, as in the mockup: Night light schedule, Power and sleep, Dock and
panel. They are links to the row that owns the setting, not new settings.

Advanced view (Phase 2, listed so nothing is lost): rotation per output, primary display, HDR, ICC
profile through colord, night light schedule (sunset to sunrise needs geoclue, an open decision).

Unavailable: `kscreen-doctor` missing gives one card naming the `kscreen` package.

### 5.2 Sound

Placement: System > Sound. Backend: PipeWire through `Quickshell.Services.Pipewire`, `wpctl` for
actions, libcanberra for system sounds.

| id | en | ar_EG | description | type | default | backend | kind |
|---|---|---|---|---|---|---|---|
| sound.output | Output device | جهاز الصوت | Where sound plays | select | system default sink | `wpctl set-default` | native |
| sound.volume | Volume | الصوت | Master volume | slider 0 to 100 | 50% | `wpctl set-volume @DEFAULT_AUDIO_SINK@` | native |
| sound.mute | Mute | كتم | Silence all output | toggle | off | `wpctl set-mute` | native |
| sound.input | Microphone | الميكروفون | Where sound is recorded from | select | system default source | `wpctl set-default` | native |
| sound.inputVolume | Microphone level | صوت الميكروفون | Recording level | slider 0 to 100 | 100% | `wpctl set-volume @DEFAULT_AUDIO_SOURCE@` | native |
| sound.inputMute | Mute microphone | كتم الميكروفون | Silence the microphone | toggle | off | `wpctl set-mute` | native |
| sound.apps | App volumes | صوت البرامج | Per-app levels | subpage | per stream | `wpctl set-volume <stream>` | native |
| sound.balance | Balance | التوازن | Left and right | slider | centre | `wpctl set-volume` | advanced |
| sound.systemSounds | System sounds | أصوات النظام | Event sounds on or off | toggle | on | libcanberra | native |

Unavailable: the existing PipeWire card.

### 5.3 Power and sleep

Placement: System > Power and sleep. Phase 1 keeps the merged Power and session page as it is.
Catalogue rows that need powerdevil (per-state timeouts, lid close, battery saver threshold,
hibernate) are blocked by F1 and stay in Power and session's existing logind-based form. Listed in
section 9.

### 5.4 The rest of System

Notifications, do not disturb, storage, multitasking, clipboard, nearby sharing, optional features,
recovery and troubleshooters are catalogue rows outside Phase 1. Section 9.

## 6. Network & internet

Placement: Network & internet > Wi-Fi and > Ethernet. Backend: NetworkManager through
`Quickshell.Networking`, `nmcli` for actions.

| id | en | ar_EG | description | type | default | backend | kind |
|---|---|---|---|---|---|---|---|
| network.wifi | Wi-Fi | الواي فاي | Turn the radio on or off | toggle | on | `nmcli radio wifi` | native |
| network.available | Available networks | الشبكات المتاحة | Name, signal and lock state | list | - | `nmcli device wifi list` | native |
| network.connect | Connect | اتصل | Asks for the password when secured | action | - | `nmcli device wifi connect` | native |
| network.saved | Saved networks | الشبكات المحفوظة | Forget a network here | subpage | - | `nmcli connection delete` | native |
| network.airplane | Airplane mode | وضع الطيران | All radios off | toggle | off | `nmcli radio all off` | native |
| network.ethernet | Ethernet | إيثرنت | Connected or not, with speed | info | - | `nmcli device status` | native |
| network.ipv4 | IP settings | إعدادات IP | Automatic or manual | choice | automatic | `nmcli con mod ipv4.method` | native |
| network.address | IP address | عنوان IP | Only in manual mode | text | - | `nmcli con mod ipv4.addresses` | native |
| network.gateway | Gateway | البوابة | Only in manual mode | text | - | `nmcli con mod ipv4.gateway` | native |
| network.dns | DNS | DNS | Optional override | text | - | `nmcli con mod ipv4.dns` | native |
| network.macRandom | Random MAC | عنوان MAC عشوائي | Per network | toggle | off | `nmcli con mod wifi.cloned-mac-address` | advanced |
| network.proxy | Proxy | البروكسي | None or manual | choice | none | `nmcli con mod proxy.method` | advanced |
| network.hostname | Device name | اسم الجهاز | Shows on the network | text | `/etc/hostname` | `hostnamectl set-hostname` | native |

Out of Phase 1: VPN, mobile hotspot, data usage (section 9).

## 7. Bluetooth & devices

Placement: Bluetooth & devices > Bluetooth. Backend: BlueZ through `Quickshell.Bluetooth`,
`bluetoothctl` for actions.

| id | en | ar_EG | description | type | default | backend | kind |
|---|---|---|---|---|---|---|---|
| bluetooth.power | Bluetooth | Bluetooth | Radio on or off | toggle | on when an adapter exists | `bluetoothctl power` | native |
| bluetooth.scan | Scan | ابحث عن أجهزة | Runs for 30 seconds | action | - | `bluetoothctl scan on` | native |
| bluetooth.devices | Devices | الأجهزة | Pair, connect, forget | list | - | `bluetoothctl pair` / `connect` / `remove` | native |
| bluetooth.battery | Battery | البطارية | Per connected device | info | - | BlueZ `Battery1` | native |
| bluetooth.name | Device name | اسم الجهاز | What others see | text | hostname | `bluetoothctl system-alias` | advanced |
| bluetooth.discoverable | Discoverable | الظهور للأجهزة التانية | Others can find this machine | toggle | off | `bluetoothctl discoverable` | advanced |
| bluetooth.transfer | Receive files | استقبال الملفات | Only if `bluez-obex` ships | toggle | off | `obexd` | advanced |

Out of Phase 1: printers, mouse, touchpad, AutoPlay, USB notifications (section 9). They are Cheap in
the catalogue only because they map to KDE modules; natively each is a Mid page.

## 8. Personalization, Apps, Time & language, Accessibility, About

### 8.1 Personalization

Placement: Personalization, with subpages Background, Colours, Themes, Lock screen, Fonts, Taskbar.
Backend: `UserTheme` (`theme.json`), `kdeglobals`, fontconfig, `kwinrc`.

| id | en | ar_EG | description | type | default | backend | kind |
|---|---|---|---|---|---|---|---|
| appearance.wallpaper | Background | خلفية سطح المكتب | Picture and fit | action | world default | wallpaper component | native |
| appearance.mode | Mode | الوضع | Light, dark or follow the theme | choice | follow theme | `UserTheme` plus `kdeglobals` | native |
| appearance.accent | Accent colour | لون التمييز | From the world palette | choice | world default | `UserTheme` | native |
| appearance.theme | Themes | الثيمات | A whole look in one click | choice | soft-paper | `UserTheme` theme | native |
| appearance.lock | Lock screen picture | شاشة القفل | Same as desktop or its own | choice | same as desktop | existing | native |
| appearance.font | Fonts | الخطوط وحجم النص | Family and size | select plus stepper 8 to 16 | ElTo default sans, 10 | fontconfig, `kdeglobals` | native |
| appearance.icons | Icons | الأيقونات | Icon theme | select | ElToLucide | `kdeglobals` | native |
| appearance.cursorSize | Pointer size | شكل المؤشر وحجمه | Accessibility also uses this | slider 16 to 48 | 24 | `kwinrc` CursorSize | native |
| dock.position | Dock position | مكان الدوك | Bottom, left or right | choice | bottom | `theme.json` dock | native |
| dock.iconSize | Dock icon size | حجم أيقونات الدوك | Taskbar mapping | slider 32 to 64 | 48 | `theme.json` dock | native |
| dock.autoHide | Auto-hide | الإخفاء التلقائي | Hide until hovered | toggle | off | `theme.json` dock | native |
| dock.magnify | Magnify on hover | تكبير عند المرور | Icon grows under the pointer | toggle | on | `theme.json` dock | native |
| dock.indicator | Running apps indicator | مؤشر البرامج المفتوحة | Dots or none | choice | dots | `theme.json` dock | native |
| appearance.notchStyle | Notch style | ستايل النوتش | Existing | choice | show | existing | native |
| appearance.motion | Soft motion | حركة ناعمة | Existing | toggle | on | existing | native |
| appearance.glass | Glass, blur, opacity | زجاج، ضباب، شفافية | Existing | toggles plus slider | existing | existing | native |

Out of Phase 1: Start layout (the launcher track owns it) and desktop widgets (the panel track).

Dock keys must match the Theme track's `theme.json` names. This is the one place this spec can drift
from live data; confirm before implementing.

### 8.2 Apps

| id | en | ar_EG | description | type | default | backend | kind |
|---|---|---|---|---|---|---|---|
| apps.browser, apps.mail, apps.calendar, apps.music, apps.video, apps.photos, apps.files, apps.terminal, apps.editor, apps.pdf | Web browser, Email, Calendar, Music player, Video player, Photos, File manager, Terminal, Text editor, PDF viewer | المتصفح، الإيميل، التقويم، مشغل الموسيقى، مشغل الفيديو، الصور، مدير الملفات، الترمنال، محرر النصوص، قارئ PDF | One row per category, description names the file types it covers | select | system default, or "مفيش برنامج متثبت" | `xdg-mime`, `mimeapps.list` | native |
| apps.reset | Reset to defaults | رجّع الافتراضي | Apps ask again next time | action | - | removes ElTo's `mimeapps.list` entries | native |
| startup.list | Start with the system | تطبيقات بداية التشغيل | One toggle per entry | list | entries as found | `~/.config/autostart` | native |
| startup.add | Add an app | ضيف برنامج | Copies the app's entry | action | - | autostart directory | native |
| startup.delay | Delay | تأخير التشغيل | Wait before starting | stepper 0 to 60 s | 0 | `X-GNOME-Autostart-Delay` | advanced |

Installed apps (catalogue, Mid) is out of Phase 1, section 9.

### 8.3 Time & language

| id | en | ar_EG | description | type | default | backend | kind |
|---|---|---|---|---|---|---|---|
| time.clock24 | 24-hour clock | ساعة 24 | Panel and lock screen | toggle | off | `control.json` | native |
| time.seconds | Show seconds | الثواني | Panel clock | toggle | off | `control.json` | native |
| time.timezone | Time zone | المنطقة الزمنية | With search | select | install timezone | `timedatectl set-timezone` | native |
| time.ntp | Set time automatically | الوقت أوتوماتيك | Network time | toggle | on | `timedatectl set-ntp` | native |
| time.dateFormat | Formats | صيغة التاريخ | Date order and digits | choice | day/month/year, Latin digits | `control.json` | native |
| time.numberDigits | Arabic-Indic digits | أرقام عربية | ٠١٢ instead of 012 | toggle | off | `control.json` | native |
| time.firstDay | First day of week | أول يوم في الأسبوع | Calendar starts on | choice | Saturday | `control.json` | native |
| time.language | Language and region | اللغة والمنطقة | Display language | choice | English | `control.json` | native |
| time.layouts | Keyboard layouts | لوحات المفاتيح | Add and remove | subpage | us, ara | `kxkbrc` | native |
| time.layoutSwitch | Switch layout | تغيير اللغة | Shows the live shortcut | info | Win+Space | KWin shortcut | native |
| time.repeatDelay | Key repeat delay | تأخير التكرار | Typing | slider 200 to 1000 ms | 600 | `kwinrc` | advanced |
| time.repeatRate | Key repeat speed | سرعة التكرار | Typing | slider 20 to 50 per second | 25 | `kwinrc` | advanced |

Out of Phase 1: speech (catalogue: no practical option on this hardware), automatic time zone
(needs geoclue).

### 8.4 Accessibility

The catalogue has nine rows; Phase 1 builds eight and shows the ninth disabled.

| id | en | ar_EG | description | type | default | backend | kind |
|---|---|---|---|---|---|---|---|
| a11y.textSize | Text size | حجم النص | Normal, large, extra large | choice | normal | font size 10, 12, 14 | native |
| a11y.reduceMotion | Visual effects | التأثيرات المرئية | Reduce animation | toggle | off | `kwinrc` AnimationDurationFactor | native |
| a11y.pointerSize | Pointer size and colour | شكل المؤشر وحجمه | Shared with Personalization | slider plus choice | 24, default theme | `kwinrc` CursorSize, cursor theme | native |
| a11y.magnifier | Magnifier | المكبّر | Full-screen zoom | toggle plus shortcut | off | KWin zoom effect | native |
| a11y.contrast | Contrast themes | سمات التباين | High-contrast colour scheme | toggle | off | KDE colour scheme variant | native |
| a11y.reader | Screen reader | قارئ الشاشة | Orca, speaks what is on screen | toggle | off | `orca` | native |
| a11y.keyboard | On-screen keyboard | لوحة المفاتيح على الشاشة | Touch and switch input | toggle | off | `plasma-keyboard` | native |
| a11y.stickyKeys | Sticky, toggle, filter and mouse keys | مفاتيح اللصق والتبديل والتصفية والماوس | Needs KAccess, which is in plasma-workspace | - | - | none available | disabled |

Out of Phase 1: colour filters (catalogue Mid, GPU cost, test on the target machine first).

### 8.5 About

| id | en | ar_EG | description | type | default | backend | kind |
|---|---|---|---|---|---|---|---|
| about.device | Device name | اسم الجهاز | Also on the network | text | hostname | `hostnamectl` | native |
| about.hardware | CPU, memory, graphics | المعالج والذاكرة وكارت الشاشة | Read only | info | - | `/proc`, `lspci` | native |
| about.build | ElTo version and build | إصدار ElTo | Read only | info | - | `/etc/os-release` | native |
| about.world | Current world | الثيم الحالي | Active theme | info | active world | `theme.json` | native |
| about.updates | Updates | التحديثات | Check only in Phase 1 | action plus info | - | `checkupdates` | native |
| about.logs | Collect logs | اجمع تقرير | One file, nothing uploaded | action | - | doctor, journalctl, dmesg | native |
| about.copy | Copy system info | انسخ معلومات النظام | To the clipboard | action | - | `wl-copy` | native |
| about.guardian | ElTo Guardian | ElTo Guardian | Protection and recovery | action | - | `elto-guardian` | native |

Collect logs writes one tarball at `/tmp/elto-report-<date>.tar.gz` containing the doctor report,
`journalctl -b -p warning`, `dmesg` and the system info on this page, then shows the path with a copy
button. Nothing leaves the machine.

## 9. Catalogue coverage: everything outside Phase 1

State column: `planned` (a category in the IA with rows not yet built) or `out` (deliberately not
built). Owner is the track that would build it. Home is Phase 1 (section 4) and is not listed here;
neither are the Phase 1 subpages above.

| Catalogue page | Windows rows | State | Owner |
|---|---|---|---|
| System | Notifications, do not disturb, storage, multitasking, clipboard, nearby sharing, optional features, recovery | planned | session and shell tracks |
| System | Power and battery per-state timeouts, battery saver threshold, lid close | planned, blocked by F1 | session track, logind-based |
| Bluetooth & devices | Printers, mouse, touchpad, AutoPlay, USB notifications | planned | session track, each is a Mid native page |
| Network & internet | VPN, mobile hotspot, data usage | planned | network work, later phase |
| Personalization | Start layout, desktop widgets | out of this window | launcher track, panel track |
| Apps | Installed apps | planned | packages track |
| Accounts | Your info, sign-in options, other users, cloud sync | planned | session track; cloud sync is out by the free-only rule |
| Time & language | Speech | out | no practical option on this hardware |
| Accessibility | Colour filters | planned | needs a GPU test first |
| Privacy & security | Telemetry (none collected, documented), app permissions, device encryption, firewall, antivirus | planned, and the mockup already draws app permissions | session track |
| Windows Update | Check and install, history, pause | planned | packages track; staged updates with a snapshot, per the study |

The Gaming page stays out of scope, as the catalogue already concludes.

## 10. Shortcuts, reconciled with the catalogue's 19

| Function | Catalogue | Default binding | Owner | Phase 1 |
|---|---|---|---|---|
| Launcher | Win key | Meta | panel track | no, panel |
| Settings | Win+I | Win+I | session, opens `elto-control` | yes |
| Quick settings | Win+A | Win+A | panel track | no |
| Notification centre | Win+N | Win+N | panel track | no |
| Search | Win+S, Win+Q | Win+S | panel track | no |
| Run dialog | Win+R | Win+R | open, KRunner is blocked | open |
| Lock | Win+L | Win+L | session, `loginctl lock-session` | yes |
| Projection | Win+P | Win+P | session, kscreen | yes, with Display |
| Clipboard history | Win+V | Win+V | session, cliphist plus watcher | yes |
| Region screenshot | Win+Shift+S | Win+Shift+S | session, spectacle | yes |
| Full screenshot | PrtScn, Win+PrtScn | PrtScn | session, spectacle | yes |
| Magnifier | Win+Plus, Win+Minus | Win+Plus | KWin zoom effect | yes |
| Snap | Win+arrows | Win+arrows | KWin | yes |
| Pinned apps | Win+1 to Win+9 | Win+1 to Win+9 | panel track | no |
| Power menu | Win+X | Win+X | panel track | no |
| Virtual desktops | Win+Ctrl+D, arrows, F4 | same | KWin | yes |
| Close, task manager | Alt+F4, Ctrl+Shift+Esc | same | KWin, System Monitor | partly, needs the monitor app |
| File manager | Win+E | Win+E | session, dolphin | only with apps |
| Emoji | Win+. | Win+. | input method track | no |

The clipboard entry is not just a shortcut: without a session autostart entry running
`wl-paste --watch cliphist store`, Win+V opens an empty history.

## 11. Dependencies

Package facts verified live on 2026-12-01 and corrected against the packages track's resolution.

| Page | Needs | Status |
|---|---|---|
| Display | kscreen | to add, verified clean of plasma-workspace |
| Display | brightnessctl | to add, smallest item |
| Display | colord | to add, only for ICC in Phase 2 |
| Display | geoclue | open decision, night light schedule and automatic time zone |
| Sound | pipewire stack | present |
| Sound | pipewire-audio | already transitive, v1 was wrong |
| Network | networkmanager plus wpa_supplicant | present, both verified |
| Bluetooth | bluez | present |
| Bluetooth | bluez-utils | to add, without it every action fails |
| Bluetooth | bluez-obex | only if file transfer ships |
| Personalization | breeze, plasma-integration, fonts | present |
| Time & language | systemd, tzdata | present |
| Time & language | xkeyboard-config | already a hard dependency of libxkbcommon, v1 was wrong |
| Apps | xdg-utils | already transitive, v1 was wrong |
| Apps | shared-mime-info, desktop-file-utils | transitive via gtk3 |
| Apps | dex | to add, and required for more than startup apps |
| Accessibility | orca, speech-dispatcher, espeak-ng | to add, the largest item |
| Accessibility | plasma-keyboard | to add |
| About and logs | pciutils, mesa-demos, vulkan-tools, pacman-contrib | present |

Architecture flag carried from v1: `plasma-integration`, in 10-session, depends on
`xdg-desktop-portal-kde`, which depends on `plasma-workspace`. The packages track has since shown
the ISO masks plasmashell and ships a check that it never runs, so the package is installed but not
started. That is the owner's call, not mine.

## 12. Open decisions

1. flatpak: the Store page and flatpak apps in Default apps, and it is what blocks the Privacy and
   security app permissions page.
2. geoclue: night light schedule and automatic time zone.
3. Sticky keys: no non-Plasma path today (F2).
4. Run dialog: fuzzel, ElTo's own drawer, or nothing.
5. Dock option names must match the Theme track's `theme.json`.

## 13. Verification

- **L0, spec only.** Nothing here is implemented, built or tested.
- **Package names and dependency chains**: verified live against archlinux.org on 2026-12-01, then
  corrected against the packages track's verified resolution.
- **Reconciled**: the catalogue's 61 settings rows and 19 shortcuts, the macOS study sections 8 to
  10, and the four mockups. Every disagreement is in section 1 or in a row note.
- **Reconciled in v3**: the build's settings map, all 73 rows and all 43 kcm verdicts, in section 14.
  Nothing is left unreconciled from the four sources named in the brief.
- **Arabic labels**: written, not reviewed by a native speaker.
- **Needs a VM before the page is written**: the exact `kscreen-doctor -j` fields for resolution and
  scale, the KWin NightColor key names, the orca start and stop path, and how `plasma-keyboard` is
  activated in a KWin-only session.

## 14. Reconciliation with the build's settings map

Against `elto-control/settings-map.json` on `cheap/settings-catalogue` (PR #156, head 5c02912):
73 rows in `categories` (43 `kcm`, 17 `planned`, 8 `page`, 5 `info`), plus a 24-row legacy
`groups` block whose rows all repeat ids from `categories`. The map is page and module level;
this spec is setting level, which is why the two directions below are not the same size.

Counts: 28 covered, 11 partially covered, 34 absent, out of 73.

### 14.1 Every map row and where it lands here

| Map row | Category | Kind | In this spec | Note |
|---|---|---|---|---|
| `p-sound` | System | page | covered | 5.2 Sound, 9 rows |
| `p-power` | System | page | covered | 5.3, existing page kept as is |
| `display` | System | kcm | partial | display.resolution, display.scale, display.arrange. Per-output rotation and primary marking are Advanced/Phase 2 |
| `night` | System | kcm | covered | display.nightLight. Schedule is Advanced/Phase 2 |
| `vdesk` | System | kcm | absent | window and desktop management, no Phase 1 page |
| `alttab` | System | kcm | absent | window and desktop management, no Phase 1 page |
| `winbehav` | System | kcm | absent | window and desktop management, no Phase 1 page |
| `effects` | System | kcm | partial | display.lowEffects and a11y.reduceMotion |
| `cat-notifications` | System | kcm | absent | planned, shell track owns the notification daemon |
| `cat-donotdisturbfocusassist` | System | kcm | absent | planned, shell track |
| `cat-powerandbattery` | System | kcm | partial | 5.3 keeps the logind form. Per-state timeouts need an idle service, see 14.3 |
| `cat-storage` | System | planned | absent | planned, packages track |
| `cat-clipboard` | System | kcm | partial | 10 Shortcuts and the cliphist dependency, no page rows |
| `cat-nearbysharing` | System | kcm | absent | planned, needs kdeconnect |
| `cat-optionalfeatures` | System | planned | absent | planned, packages track |
| `cat-recoveryandtroubleshoote` | System | planned | absent | planned, packages track |
| `p-bluetooth` | Bluetooth & devices | page | covered | 7 Bluetooth |
| `btadv` | Bluetooth & devices | kcm | covered | bluetooth.devices, bluetooth.transfer, bluetooth.discoverable |
| `mouse` | Bluetooth & devices | kcm | absent | not a Phase 1 page |
| `touchpad` | Bluetooth & devices | kcm | absent | not a Phase 1 page |
| `keyboard` | Bluetooth & devices | kcm | partial | time.layouts, time.repeatDelay, time.repeatRate. Pointer settings are not in it |
| `printers` | Bluetooth & devices | kcm | absent | not a Phase 1 page |
| `cat-autoplay` | Bluetooth & devices | kcm | absent | planned |
| `cat-usbnotifications` | Bluetooth & devices | kcm | absent | planned |
| `p-network` | Network & internet | page | covered | 6 Network |
| `netadv` | Network & internet | kcm | covered | network.saved, network.ipv4, network.dns, network.macRandom |
| `proxy` | Network & internet | kcm | covered | network.proxy |
| `cat-ethernet` | Network & internet | kcm | covered | network.ethernet, network.ipv4 |
| `cat-vpn` | Network & internet | kcm | absent | planned, needs VPN plugins |
| `cat-airplanemode` | Network & internet | planned | covered | network.airplane |
| `cat-mobilehotspot` | Network & internet | kcm | absent | planned, needs dnsmasq and firewall rules |
| `cat-datausage` | Network & internet | planned | absent | planned |
| `p-appearance` | Personalization | page | covered | 8.1 appearance.mode, appearance.accent, appearance.wallpaper |
| `p-themes` | Personalization | page | covered | appearance.theme |
| `colors` | Personalization | kcm | partial | mode and accent only, no app-colour editor |
| `cursor` | Personalization | kcm | partial | appearance.cursorSize and a11y.pointerSize, no cursor theme choice |
| `fonts` | Personalization | kcm | covered | appearance.font |
| `icons` | Personalization | kcm | covered | appearance.icons |
| `lock` | Personalization | kcm | partial | appearance.lock covers the picture, the lock-after timeout is absent |
| `cat-background` | Personalization | kcm | covered | appearance.wallpaper |
| `cat-start` | Personalization | planned | absent | out of this window, launcher track |
| `cat-taskbar` | Personalization | planned | covered | dock.position, dock.iconSize, dock.autoHide, dock.magnify, dock.indicator, from theme.json not the Plasma panel |
| `cat-widgets` | Personalization | info | absent | no widgets by design, matches the map's info row |
| `defaults` | Apps | kcm | covered | apps.browser to apps.pdf plus apps.reset |
| `startup` | Apps | kcm | covered | startup.list, startup.add, startup.delay |
| `cat-installedapps` | Apps | planned | absent | planned, packages track |
| `users` | Accounts | kcm | absent | planned, session track |
| `cat-signinoptions` | Accounts | planned | absent | planned, session track |
| `cat-cloudsyncwindowsbackup` | Accounts | info | absent | info, excluded by the free-only rule |
| `region` | Time & language | kcm | partial | time.language, time.dateFormat, time.numberDigits. The locale change at next login is absent |
| `cat-dateandtime` | Time & language | kcm | covered | time.timezone, time.ntp, time.clock24, time.seconds, time.firstDay |
| `cat-speech` | Time & language | info | absent | info, no practical option on this hardware |
| `acc-cursor` | Accessibility | kcm | partial | a11y.pointerSize size only, no theme |
| `acc-keyboard` | Accessibility | kcm | partial | time.layouts |
| `cat-textsize` | Accessibility | kcm | covered | a11y.textSize |
| `cat-visualeffects` | Accessibility | kcm | covered | a11y.reduceMotion |
| `cat-magnifier` | Accessibility | kcm | covered | a11y.magnifier |
| `cat-colorfilters` | Accessibility | kcm | absent | Phase 2, needs a GPU test first |
| `cat-contrastthemes` | Accessibility | kcm | covered | a11y.contrast |
| `cat-screenreadernarrator` | Accessibility | planned | covered | a11y.reader |
| `cat-stickytogglefilterandmou` | Accessibility | kcm | covered | a11y.stickyKeys, disabled row with the reason |
| `cat-onscreenkeyboard` | Accessibility | planned | covered | a11y.keyboard |
| `cat-telemetryanddiagnostics` | Privacy & security | info | absent | info, nothing collected |
| `cat-apppermissions` | Privacy & security | planned | absent | planned, blocked on the flatpak decision |
| `cat-deviceencryption` | Privacy & security | planned | absent | planned, installer track |
| `cat-firewall` | Privacy & security | planned | absent | planned |
| `cat-antiviruswindowssecurity` | Privacy & security | info | absent | info, not needed for parity |
| `cat-checkforupdatesandinstal` | Update & recovery | planned | absent | planned, packages track. About carries a check-only row |
| `cat-updatehistory` | Update & recovery | planned | absent | planned, packages track |
| `cat-pauseupdatesandactivehou` | Update & recovery | planned | absent | planned, packages track |
| `p-about` | About | page | covered | 8.5 About |
| `aboutdistro` | About | kcm | covered | about.hardware, about.build |
| `p-allpanels` | About | page | absent | design difference: this spec opens the panel in place from an Advanced badge instead of a separate all-panels page |

### 14.2 Rows in this spec that the map does not carry

These are the setting-level rows. Per mockup 4 every setting is a row in the map, because search
and deep links read it, so each of these should be added as a row under its page: otherwise it
cannot be searched and cannot be linked to from Home, Quick settings or the tray.

| Page | Rows missing from the map |
|---|---|
| Display | display.brightness, display.lowEffects (the map has the effects KCM row, not the setting) |
| Sound | sound.volume, sound.mute, sound.inputVolume, sound.inputMute, sound.balance, sound.systemSounds (the map has one soundadv row) |
| Network | network.wifi, network.available, network.connect, network.hostname |
| Bluetooth | bluetooth.name, bluetooth.battery |
| Personalization | appearance.notchStyle, appearance.motion, appearance.glass, dock.position, dock.iconSize, dock.autoHide, dock.magnify, dock.indicator |
| Time and language | time.clock24, time.seconds, time.numberDigits, time.firstDay, time.layoutSwitch, time.repeatDelay, time.repeatRate |
| Apps | apps.reset, startup.delay |
| Accessibility | a11y.pointerSize theme choice |
| About | about.updates, about.logs, about.copy, about.guardian, about.world. Collect logs exists nowhere in the map |

Two map rows have no counterpart here for a design reason rather than an omission:
`p-allpanels` (this spec opens the panel in place from an Advanced badge) and `cat-widgets`
(the map's own info row says there are no widgets).

### 14.3 The 43 kcm rows: buildable natively, and what it needs

`native` means a Quickshell control on the backend under the module, with no Plasma module
shipped. `needs-package` means native but it drags in something new. `blocked` means no path.

| Map row | Module | Package | Verdict | What it needs |
|---|---|---|---|---|
| `display` | `kcm_kscreen` | `kscreen` | native | kscreen-doctor. Needs the kscreen package |
| `night` | `kcm_nighttime` | `plasma-workspace` | native | KWin NightColor keys in kwinrc plus a reconfigure. No package, no KCM |
| `vdesk` | `kcm_kwin_virtualdesktops` | `kwin` | native | kwinrc desktop rows or the KWin D-Bus call. No package |
| `alttab` | `kcm_kwintabbox` | `kwin` | native | kwinrc TabBox. The switcher visuals come from breeze, already installed |
| `winbehav` | `kcm_kwinoptions` | `kwin` | native | kwinrc Windows group: focus, titlebar actions, snapping policy. No package |
| `effects` | `kcm_kwin_effects` | `kwin` | native | kwinrc Plugins, enable or disable by name. No package |
| `cat-notifications` | `kcm_notifications` | `-` | native | ElTo owns the notification daemon already. No package |
| `cat-donotdisturbfocusassist` | `kcm_notifications` | `-` | native | same daemon, a mode flag. No package |
| `cat-powerandbattery` | `kcm_powerdevil` | `-` | partial | powerdevil pulls plasma-workspace, so the KCM is out. logind covers lock and suspend and UPower covers the battery state, but screen and sleep timeouts need a small idle watcher in the shell, and battery saver has no non-Plasma equivalent |
| `cat-clipboard` | `kcm_clipboard` | `-` | native | cliphist plus wl-clipboard, with the watcher started by dex |
| `cat-nearbysharing` | `kcm_kdeconnect` | `-` | needs-package | kdeconnect plus its daemon, not in the lists. Phase 2 |
| `btadv` | `kcm_bluetooth` | `bluedevil` | native | bluetoothctl. Needs bluez-utils |
| `mouse` | `kcm_mouse` | `plasma-desktop` | native | kwinrc Libinput section per device: acceleration, buttons, scroll. No package |
| `touchpad` | `kcm_touchpad` | `plasma-desktop` | native | same Libinput section: tap to click, scroll direction. No package |
| `keyboard` | `kcm_keyboard` | `plasma-desktop` | native | kxkbrc for layouts and kwinrc for repeat. xkeyboard-config is already transitive |
| `printers` | `kcm_printer_manager` | `print-manager` | needs-package | cups, avahi and lpadmin or lpstat. New packages and a service, so Phase 2 |
| `cat-autoplay` | `kcm_device_automounter` | `-` | partial | ElTo has no device automounter. Would need udiskie or our own, plus rules. Phase 2 |
| `cat-usbnotifications` | `kcm_device_automounter` | `-` | partial | same automounter dependency. Phase 2 |
| `netadv` | `kcm_networkmanagement` | `plasma-nm` | native | nmcli. No package |
| `proxy` | `kcm_proxy` | `kio-extras` | native | two surfaces: nmcli for the per-connection proxy, and a kdeglobals ProxyType write for the KIO-level proxy. No package |
| `cat-ethernet` | `kcm_networkmanagement` | `-` | native | nmcli. No package |
| `cat-vpn` | `kcm_networkmanagement` | `-` | needs-package | nmcli plus the networkmanager VPN plugin packages. Phase 2 |
| `cat-mobilehotspot` | `kcm_networkmanagement` | `-` | needs-package | nmcli shared mode plus dnsmasq and firewall rules, both NM optdepends. Phase 2 |
| `colors` | `kcm_colors` | `plasma-workspace` | native | kdeglobals plus the generated scheme files from the Theme track. No package |
| `cursor` | `kcm_cursortheme` | `plasma-workspace` | native | kwinrc CursorTheme and CursorSize plus XCURSOR_THEME. breeze-cursors is already installed |
| `fonts` | `kcm_fonts` | `plasma-workspace` | native | kdeglobals font keys plus fontconfig. No package |
| `icons` | `kcm_icons` | `plasma-workspace` | native | kdeglobals Theme key. No package |
| `lock` | `kcm_screenlocker` | `kscreenlocker` | native | kscreenlockerrc: lock after, wallpaper. kscreenlocker is installed |
| `cat-background` | `kcm_wallpaper` | `-` | native | the existing wallpaper component. No package |
| `defaults` | `kcm_componentchooser` | `plasma-workspace` | native | xdg-mime and mimeapps.list. xdg-utils is already transitive |
| `startup` | `kcm_autostart` | `plasma-workspace` | native | the autostart directory, with dex as the runner |
| `users` | `kcm_users` | `plasma-workspace` | native | accounts-daemon over D-Bus plus useradd and chpasswd through polkit. accountsservice is already transitive, the work is Mid |
| `region` | `kcm_regionandlang` | `plasma-workspace` | native | localectl plus the LC_ variables in plasma-localerc, effective next login. No package |
| `cat-dateandtime` | `kcm_clock` | `-` | native | timedatectl plus control.json for the display preferences. No package |
| `acc-cursor` | `kcm_cursortheme` | `plasma-workspace` | native | as cursor above |
| `acc-keyboard` | `kcm_keyboard` | `plasma-desktop` | native | as keyboard above |
| `cat-textsize` | `kcm_fonts` | `-` | native | kdeglobals font size, or fontconfig scaling. No package |
| `cat-visualeffects` | `kcm_kwin_effects` | `-` | native | kwinrc Plugins. No package |
| `cat-magnifier` | `kcm_kwin_effects` | `-` | native | the KWin zoom effect. No package |
| `cat-colorfilters` | `kcm_colorblindnesscorrection` | `-` | verify | kwinrc Plugins if the colour-blindness correction effect ships with kwin. Needs a VM check before the row is promised |
| `cat-contrastthemes` | `kcm_colors` | `-` | native | kdeglobals colour scheme. No package |
| `cat-stickytogglefilterandmou` | `kcm_access` | `-` | blocked | kaccess lives in plasma-workspace and there is no non-Plasma equivalent. The one row in the map that genuinely cannot be built |
| `aboutdistro` | `kcm_about-distro` | `kinfocenter` | native | /etc/os-release, lscpu, lspci, free. No package |

Verdict counts: 34 native, 3 partial, 4 need a package, 1 needs a VM check, 1 blocked.

The one blocked row is `cat-stickytogglefilterandmou`, blocked for the reason in F2: KAccess is
part of plasma-workspace. Everything else in the map can be built natively, so the architecture
rule costs exactly one setting rather than a page.

### 14.4 Arabic labels: differences, not overwrites

The map's ar_EG and the strings already shipped in `i18n.json` on main disagree in six places,
and my wording differs from the map in more. Nothing has been overwritten: the map and the
shipped file are untouched. Someone has to pick one wording per setting before the build shows
two different Arabic words for the same thing.

| Setting | Shipped `i18n.json` | Map | This spec |
|---|---|---|---|
| appearance | الشكل | المظهر | الشكل, kept from the shipped file |
| themes | الثيمات | السمات | الثيمات |
| about | عن ElTo | حول هذا الجهاز | عن ElTo |
| bluetooth | Bluetooth | بلوتوث | Bluetooth |
| network | الشبكة | الواي فاي والشبكة | الشبكة |
| wallpaper | خلفية سطح المكتب | الخلفية | خلفية سطح المكتب, shipped wording applied |
| dock and taskbar | الدوك | شريط المهام | الدوك, by explicit override: it is a dock, and calling it a taskbar is wrong |
| text size | - | حجم النص | حجم النص, map wording applied |
| visual effects | - | التأثيرات المرئية | التأثيرات المرئية, map wording applied |
| magnifier | - | المكبّر | المكبّر, map wording applied |
| on-screen keyboard | - | لوحة المفاتيح على الشاشة | لوحة المفاتيح على الشاشة, map wording applied |
| contrast | - | سمات التباين | سمات التباين, map wording applied |
| startup apps | - | تطبيقات بداية التشغيل | تطبيقات بداية التشغيل, map wording applied |
| default apps | - | التطبيقات الافتراضية | التطبيقات الافتراضية, map wording applied |
| ethernet | - | إيثرنت | إيثرنت, map wording applied |
| pointer | - | شكل المؤشر وحجمه | شكل المؤشر وحجمه, map wording applied |
| fonts | - | الخطوط وحجم النص | الخطوط وحجم النص, map wording applied |
| date and time | - | التاريخ والوقت | التاريخ والوقت as the page label, map wording applied |
| sticky keys | - | مفاتيح اللصق والتبديل والتصفية والماوس | مفاتيح اللصق والتبديل والتصفية والماوس, map wording applied |

**Decision, applied in v3.1.** Shipped wording wins where the page already exists, because it is
what the user has seen: appearance الشكل, themes الثيمات, about عن ElTo, Bluetooth, network الشبكة,
wallpaper خلفية سطح المكتب. The map's wording wins for rows and pages that do not exist yet, and
those labels are now written into the tables above: حجم النص, التأثيرات المرئية, المكبّر, لوحة
المفاتيح على الشاشة, سمات التباين, تطبيقات بداية التشغيل, التطبيقات الافتراضية, إيثرنت, شكل المؤشر
وحجمه, الخطوط وحجم النص, التاريخ والوقت, مفاتيح اللصق والتبديل والتصفية والماوس.

One override, from the coordinator: the dock row is الدوك in both places. The map's شريط المهام is
wrong for a dock, so the shipped word stands there regardless of the rule above.

