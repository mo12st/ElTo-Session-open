# ElTo Control: Phase 1 native pages, specification

**Status: specification only.** No page code here is written, built or tested. Every behavior
below is at level **L0 (spec)**. Package and dependency facts are the exception: they were read
live from the archlinux.org package API on 2026-12-01 (Plasma 6.8.3, core/extra, no AUR).

Scope: the ten Phase 1 pages of the unified Settings window, Display, Sound, Network, Bluetooth,
Appearance and Dock, Time and language, Default apps, Startup apps, Accessibility basics, and
About with Collect logs. Themes (the implementer's own ThemesPage) and Power and session (already
merged) keep their current behavior and are not re-specified here.

## 0. Conventions every page follows

**Controls.** Rows are `ElRow`. One row is one setting. The control types are:

| Type | Meaning | Control |
|---|---|---|
| toggle | on or off | `ElToggle` |
| choice | two to six options, all visible | segmented buttons inside `ElRow` |
| select | more than six options, or a list | dropdown, or a subpage for lists |
| slider | continuous value, number shown at the right | slider in `ElRow` |
| stepper | integer with minus and plus | `ElButton` pair |
| action | one-shot, no state | `ElButton` |
| info | read-only text | text in `ElRow` |
| subpage | opens a child view | chevron in `ElRow` |
| text | single-line input | field in `ElRow` |

**Applying.** A change applies instantly and the page re-reads the backend after the call, as the
merged pages already do. The one exception is Display, which needs a confirm window (section 1).

**Defaults column.** The value a fresh install shows when nothing has been configured. Where the
real value lives in a system file, the default is whatever the system reports. ElTo never invents
a value for a system setting.

**Unavailable.** Every page keeps the owner's third condition: a clear card with the reason and
what fixes it, never a dead control. "The package is missing" is its own card, separate from
"the service is not running".

**Errors.** The tool's stderr shows inline under the row, never a modal.

**i18n.** Every string is a key in `i18n.json` with `en` and `ar_EG`. Keys below are page-prefixed.
Arabic is Egyptian colloquial and matches the tone of the existing file (الشكل، الصوت، الشبكة،
مفيش، دلوقتي، زي ما كان). Layout stays left-to-right, Arabic is words only, as approved today.

**Style.** No hex colors in page code. Colors, radii and fonts come from `Theme` tokens.

## 1. Display

Backend: `kscreen-doctor` (package `kscreen`) for outputs, KWin's own Night Color keys for the
night light, `brightnessctl` for backlight, `colormgr` (package `colord`) for ICC profiles.

State read: `kscreen-doctor -j` gives outputs, modes, scale, rotation, position, HDR capability and
color profile. `brightnessctl -m` gives backlight. KWin's `NightColor` config group gives the night
light. Apply is a single `kscreen-doctor` call with the whole output config, then a 15-second card,
"احتفظ بالتغييرات؟", with Keep and Revert. No answer reverts to the config captured before the
change. This is the only page where changes are not instant, because a wrong resolution can leave
a user with a black screen.

| Key | English | ar_EG | Type | Default | Backend call |
|---|---|---|---|---|---|
| display.enabled | This display | الشاشة دي | toggle | on for every connected output | `output.<name>.enable` / `.disable` |
| display.resolution | Resolution | الدقة | select | the output's preferred mode | `output.<name>.mode.<WxH@R>` |
| display.refresh | Refresh rate | معدل التحديث | select | highest at the chosen resolution | part of the same mode id |
| display.scale | Scale | التكبير | choice (100, 125, 150, 175, 200%) | 100% | `output.<name>.scale.<value>` |
| display.rotation | Rotation | الدوران | choice (normal, 90, 180, 270) | normal | `output.<name>.rotation.<normal,left,inverted,right>` |
| display.arrange | Arrange displays | ترتيب الشاشات | subpage | side by side in connector order | `output.<name>.position.<x>,<y>` |
| display.primary | Primary display | الشاشة الأساسية | select | first enabled output | `output.<name>.priority.1` |
| display.hdr | HDR | HDR | toggle, shown only if the output reports HDR | off | `output.<name>.hdr.enable` |
| display.colorProfile | Color profile | ملف الألوان | select (None, then this device's colord profiles) | None | `colormgr device-profile-assign` |
| display.nightLight | Night light | الإضاءة الليلية | toggle | off | KWin `NightColor` `Enabled` |
| display.nightSchedule | Schedule | التوقيت | choice (sunset to sunrise, custom) | custom | `NightColor` `Mode` |
| display.nightStart | From | من | time field | 19:00 | `NightColor` `StartTime` |
| display.nightEnd | To | إلى | time field | 07:00 | `NightColor` `StopTime` |
| display.nightTemp | Warmth | درجة الحرارة | slider 1700 to 6500 K | 4500 K | `NightColor` `TargetTemperature` |
| display.brightness | Brightness | السطوع | slider 1 to 100% | current backlight | `brightnessctl set N%` |

Notes.

- Sunset to sunrise needs a location, which means `geoclue`, still an open owner decision. Without
  it the option stays visible but disabled with the reason.
- The HDR row is hidden, not disabled, when the output does not report HDR.
- The brightness row is hidden when `/sys/class/backlight` is empty.
- One group per connected output; with a single display the group has no header.
- Unavailable: `kscreen-doctor` missing gives one card, "إعدادات الشاشة محتاجة حزمة kscreen".

## 2. Sound

Backend: PipeWire through `Quickshell.Services.Pipewire` (the same import `Volume.qml` uses) with
`wpctl` for actions. System sound events use libcanberra, which kwin already depends on.

| Key | English | ar_EG | Type | Default | Backend call |
|---|---|---|---|---|---|
| sound.output | Output device | جهاز الصوت | select | system default sink | `wpctl set-default <id>` |
| sound.volume | Volume | الصوت | slider 0 to 100 | 50% | `wpctl set-volume @DEFAULT_AUDIO_SINK@ N%` |
| sound.mute | Mute | كتم | toggle | off | `wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle` |
| sound.input | Microphone | الميكروفون | select | system default source | `wpctl set-default <id>` |
| sound.inputVolume | Microphone level | صوت الميكروفون | slider 0 to 100 | 100% | `wpctl set-volume @DEFAULT_AUDIO_SOURCE@ N%` |
| sound.inputMute | Mute microphone | كتم الميكروفون | toggle | off | `wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle` |
| sound.balance | Balance | التوازن | slider left to right | centre | `wpctl set-volume <id> L%,R%` |
| sound.apps | App volumes | صوت البرامج | subpage, one slider per stream | per stream | `wpctl set-volume <stream>` |
| sound.systemSounds | System sounds | أصوات النظام | toggle | on | libcanberra event playback |
| sound.test | Test speakers | جرّب الصوت | action | - | `canberra-gtk-play` |

Notes.

- Bluetooth sinks appear in Output device only when `pipewire-audio` is installed, see section 12.
- Unavailable: the existing card when PipeWire is not running or no sink exists.

## 3. Network

Backend: NetworkManager through `Quickshell.Networking` for state and `nmcli` for actions, the same
pattern the merged page uses.

| Key | English | ar_EG | Type | Default | Backend call |
|---|---|---|---|---|---|
| network.wifi | Wi-Fi | الواي فاي | toggle | on | `nmcli radio wifi on` / `off` |
| network.airplane | Airplane mode | وضع الطيران | toggle | off | `nmcli radio all off` |
| network.available | Available networks | الشبكات المتاحة | select, list with signal and lock icon | - | `nmcli -t -f SSID,SIGNAL,SECURITY,IN-USE device wifi list` |
| network.connect | Connect | اتصل | action with a password field when secured | - | `nmcli device wifi connect <ssid> password <pw>` |
| network.saved | Saved networks | الشبكات المحفوظة | subpage with Forget | - | `nmcli connection show` / `connection delete` |
| network.wired | Cable | الكابل | info | - | `nmcli device status` |
| network.ipv4 | IP settings | إعدادات IP | choice (automatic, manual) | automatic | `nmcli con mod ipv4.method` |
| network.address | IP address | عنوان IP | text, only in manual | - | `nmcli con mod ipv4.addresses` |
| network.gateway | Gateway | البوابة | text, only in manual | - | `nmcli con mod ipv4.gateway` |
| network.dns | DNS | DNS | text, optional | - | `nmcli con mod ipv4.dns` |
| network.macRandom | Random MAC | عنوان MAC عشوائي | toggle | off | `nmcli con mod wifi.cloned-mac-address random` |
| network.proxy | Proxy | البروكسي | choice (none, manual) | none | `nmcli con mod proxy.method` |
| network.hostname | Device name | اسم الجهاز | text | `/etc/hostname` | `hostnamectl set-hostname` |

Notes.

- Privileged changes go through `polkit-kde-agent`, already shipped.
- Unavailable card stays exactly as today when NetworkManager is not running.

## 4. Bluetooth

Backend: BlueZ through `Quickshell.Bluetooth` for state and `bluetoothctl` for actions, which needs
`bluez-utils`.

| Key | English | ar_EG | Type | Default | Backend call |
|---|---|---|---|---|---|
| bluetooth.power | Bluetooth | Bluetooth | toggle | on when an adapter exists | `bluetoothctl power on` / `off` |
| bluetooth.name | Device name | اسم الجهاز | text | hostname | `bluetoothctl system-alias` |
| bluetooth.discoverable | Discoverable | الظهور للأجهزة التانية | toggle | off | `bluetoothctl discoverable on` / `off` |
| bluetooth.scan | Scan | ابحث عن أجهزة | action, runs for 30 s | - | `bluetoothctl scan on` |
| bluetooth.devices | Devices | الأجهزة | list with Pair, Connect, Forget | - | `bluetoothctl pair` / `connect` / `remove` |
| bluetooth.battery | Battery | البطارية | info per connected device | - | BlueZ `Battery1` over D-Bus |
| bluetooth.transfer | Receive files | استقبال الملفات | toggle, only if `bluez-obex` ships | off | `obexd` |

Notes.

- Arabic keeps "Bluetooth" in Latin, as the existing `i18n.json` already does.
- Unavailable: the existing no-adapter card.

## 5. Appearance and Dock

This page exists today as `AppearancePage.qml`. The rows below are the complete Phase 1 set. Keys
and behavior that already ship stay unchanged.

Backend: `UserTheme` (`theme.json`) and `Theme` tokens, `kdeglobals` for app colors, fontconfig for
fonts, `kwinrc` for cursor size and animation speed.

| Key | English | ar_EG | Type | Default | Backend call |
|---|---|---|---|---|---|
| appearance.theme | Theme | الثيم | choice of Worlds | soft-paper | `UserTheme` theme |
| appearance.mode | Mode | الوضع | choice (light, dark, follow theme) | follow theme | `UserTheme` plus `kdeglobals` ColorScheme |
| appearance.accent | Accent color | لون التمييز | choice from the world palette | world default | `UserTheme` accent |
| appearance.wallpaper | Desktop wallpaper | خلفية الشاشة | action, opens the picker | world default | existing wallpaper component |
| appearance.lock | Lock screen | شاشة القفل | choice (same as desktop, separate) | same as desktop | existing |
| appearance.login | Login screen | شاشة الدخول | choice (same as desktop, separate) | same as desktop | existing |
| appearance.font | Font | الخط | select from installed families | ElTo default sans | fontconfig user config |
| appearance.fontSize | Font size | حجم الخط | stepper 8 to 16 | 10 | `kdeglobals` font |
| appearance.icons | Icons | الأيقونات | select | ElToLucide | `kdeglobals` Theme |
| appearance.cursorSize | Cursor size | حجم المؤشر | slider 16 to 48 | 24 | `kwinrc` CursorSize |
| dock.position | Dock position | مكان الدوك | choice (bottom, left, right) | bottom | `theme.json` dock position |
| dock.iconSize | Dock icon size | حجم أيقونات الدوك | slider 32 to 64 | 48 | `theme.json` dock icon size |
| dock.autoHide | Auto-hide | الإخفاء التلقائي | toggle | off | `theme.json` dock auto-hide |
| dock.magnify | Magnify on hover | تكبير عند المرور | toggle | on | `theme.json` dock magnify |
| dock.indicator | Running apps indicator | مؤشر البرامج المفتوحة | choice (dots, none) | dots | `theme.json` dock indicator |
| appearance.notchStyle | Notch style | ستايل النوتش | choice, existing | show | existing |
| appearance.motion | Soft motion | حركة ناعمة | toggle, existing | on | existing |
| appearance.glass | Glass | زجاج | toggle, existing | existing | existing |
| appearance.blur | Blur | ضباب | toggle, existing | existing | existing |
| appearance.opacity | Glass opacity | الشفافية | slider, existing | existing | existing |
| appearance.animationSpeed | Animation speed | سرعة الحركة | choice (off, normal, fast) | normal | `kwinrc` AnimationDurationFactor |

Notes.

- The dock rows depend on the Theme track's `theme.json` key names. Confirm them with that track
  before implementing, they are the one place this spec could silently diverge from live data.
- `appearance.mode` must write both ElTo tokens and the KDE color scheme, or KDE apps keep the
  wrong colors while ElTo's own windows change.

## 6. Time and language

Backend: `timedatectl` and `localectl` (systemd), KWin's input config for layouts and key repeat,
fontconfig for language, and the existing `control.json` for display preferences.

| Key | English | ar_EG | Type | Default | Backend call |
|---|---|---|---|---|---|
| time.clock24 | 24-hour clock | ساعة 24 | toggle | off | `control.json` |
| time.seconds | Show seconds | الثواني | toggle | off | `control.json` |
| time.timezone | Time zone | المنطقة الزمنية | select with search | install timezone | `timedatectl set-timezone` |
| time.ntp | Set time automatically | الوقت أوتوماتيك | toggle | on | `timedatectl set-ntp true` |
| time.autoTimezone | Automatic time zone | المنطقة الزمنية أوتوماتيك | toggle | off | `geoclue`, disabled without it |
| time.dateFormat | Date format | صيغة التاريخ | choice (day/month/year, month/day/year, year-month-day) | day/month/year | `control.json` |
| time.firstDay | First day of week | أول يوم في الأسبوع | choice | Saturday | `control.json` |
| time.language | Language | اللغة | choice (English, Egyptian Arabic) | English | existing `control.json` |
| time.numberDigits | Arabic-Indic digits | أرقام عربية | toggle, ٠١٢ or 012 | off | `control.json` |
| time.layouts | Keyboard layouts | لوحات المفاتيح | subpage, add and remove | us, ara | `kxkbrc` layout list |
| time.layoutSwitch | Switch layout | تغيير اللغة | info, shows the live shortcut | Win+Space | KWin global shortcut |
| time.repeatDelay | Key repeat delay | تأخير التكرار | slider 200 to 1000 ms | 600 | `kwinrc` RepeatDelay |
| time.repeatRate | Key repeat speed | سرعة التكرار | slider 20 to 50 per second | 25 | `kwinrc` RepeatRate |

Notes.

- Layout switching needs `xkeyboard-config`, see section 12.
- `time.clock24`, `time.seconds`, `time.dateFormat`, `time.firstDay` and `time.numberDigits` are
  read by the panel's `Clock.qml`, so the panel must watch `control.json` for them.

## 7. Default apps

Backend: `xdg-mime` (package `xdg-utils`) plus `~/.config/mimeapps.list`. Candidate apps are read
from installed `.desktop` files.

One `select` row per category. The Default column is the system default read from `mimeapps.list`.
When a category has no installed app, the row shows "مفيش برنامج متثبت" and no picker.

| Key | English | ar_EG | Default today |
|---|---|---|---|
| apps.browser | Web browser | المتصفح | none installed |
| apps.mail | Email | الإيميل | none installed |
| apps.calendar | Calendar | التقويم | none installed |
| apps.music | Music player | مشغل الموسيقى | none installed |
| apps.video | Video player | مشغل الفيديو | none installed |
| apps.photos | Photos | الصور | none installed |
| apps.files | File manager | مدير الملفات | dolphin, only under `--with-apps` |
| apps.terminal | Terminal | الترمنال | foot or konsole, only under `--with-apps` |
| apps.editor | Text editor | محرر النصوص | kate, only under `--with-apps` |
| apps.pdf | PDF viewer | قارئ PDF | okular, only under `--with-apps` |
| apps.reset | Reset to defaults | رجّع الافتراضي | action, removes ElTo's `mimeapps.list` entries |

Notes.

- Each category maps to a MIME group, not a single type: browser is `text/html` plus the
  `x-scheme-handler` entries, video is `video/*`, and so on. That mapping is one constant in the
  page code, written down so it is reviewable.
- Flatpak-exported `.desktop` entries appear only when flatpak is installed, an open owner decision.
- Unavailable: `xdg-mime` missing gives a card naming `xdg-utils`.

## 8. Startup apps

Backend: `~/.config/autostart/*.desktop`, read and written directly, plus the session's autostart
handler.

| Key | English | ar_EG | Type | Default | Backend |
|---|---|---|---|---|---|
| startup.list | Start with the system | البرامج اللي بتفتح مع النظام | list, one toggle per entry | entries as found | `Hidden=` in the autostart file |
| startup.add | Add an app | ضيف برنامج | action, picker of installed apps | - | copies the app's `.desktop` into autostart |
| startup.remove | Remove | شيل | action per row | - | deletes the autostart copy |
| startup.delay | Delay | تأخير التشغيل | stepper 0 to 60 s | 0 | `X-GNOME-Autostart-Delay` |

Notes.

- If the session has no autostart handler (dex or equivalent), the page says so instead of
  pretending: "البرامج دي مش هتفتح لحد ما الجلسة تشغلها". This is a real gap today, see section 12.

## 9. Accessibility basics

| Key | English | ar_EG | Type | Default | Backend |
|---|---|---|---|---|---|
| a11y.reader | Screen reader | قارئ الشاشة | toggle | off | starts and stops `orca` |
| a11y.readerRate | Voice speed | سرعة الصوت | slider, only when the reader is on | orca default | orca settings |
| a11y.keyboard | On-screen keyboard | كيبورد على الشاشة | toggle | off | `plasma-keyboard` |
| a11y.zoom | Screen zoom | تكبير الشاشة | toggle plus shortcut info | off | KWin zoom effect |
| a11y.largeText | Large text | خط كبير | choice (normal, large, extra large) | normal | font size 10, 12, 14 |
| a11y.contrast | High contrast | تباين عالي | toggle | off | KDE color scheme variant |
| a11y.reduceMotion | Reduce motion | قلل الحركة | toggle | off | `kwinrc` AnimationDurationFactor 0 |
| a11y.stickyKeys | Sticky keys | الأزرار اللاصقة | disabled row | - | needs `kaccess` |

Notes.

- Sticky keys and slow keys have no non-Plasma implementation in the official repos: `kaccess`
  lives in `plasma-workspace`, which is blocked. The row is shown disabled with the reason, which
  is what the owner's third condition asks for, instead of a switch that does nothing.
- Unavailable: the reader toggle is disabled with a card when `orca` is not installed, the keyboard
  toggle when `plasma-keyboard` is not installed.

## 10. About and Collect logs

Info rows, read only: ElTo version and build date (`/etc/os-release`), kernel (`uname -r`), session
type, Qt and Quickshell versions, CPU, GPU, memory, disk, hostname.

| Key | English | ar_EG | Type | Default | Backend |
|---|---|---|---|---|---|
| about.world | World | الثيم الحالي | info | active world | `theme.json` |
| about.updates | Updates | التحديثات | action plus info | - | `checkupdates` from pacman-contrib |
| about.logs | Collect logs | اجمع تقرير | action | - | see below |
| about.copy | Copy system info | انسخ معلومات النظام | action | - | `wl-copy` |
| about.guardian | ElTo Guardian | ElTo Guardian | action, existing | - | `elto-guardian` |

Collect logs: one tarball at `/tmp/elto-report-<date>.tar.gz` containing the `elto-doctor` report,
`journalctl -b -p warning`, `dmesg`, and the same system info the About page shows. The page then
shows the path with a Copy path button. Nothing is uploaded anywhere and nothing touches the
network. The report must be readable by the user who created it and nothing else.

## 11. Shortcuts in Phase 1

| Function | Default binding | Owner | Package |
|---|---|---|---|
| Screenshot region | Win+Shift+S | session, calls spectacle | spectacle |
| Clipboard history | Win+V | session, cliphist with a watcher | cliphist, wl-clipboard |
| Lock | Win+L | session, `loginctl lock-session` | kscreenlocker |
| Settings | Win+I | session, `elto-control` | - |
| Show desktop | Win+D | KWin | - |
| Task switcher | Alt+Tab | KWin | - |
| Window tiling | Win+arrows | KWin | - |
| Switch keyboard layout | Win+Space | KWin | xkeyboard-config |
| Volume and mute | media keys | KWin, calls wpctl | pipewire |
| Brightness | brightness keys | session, calls brightnessctl | brightnessctl |
| Media play and pause | media keys | KWin, calls playerctl | playerctl |
| Terminal | open, needs a decision | session | foot or konsole, only with apps |
| File manager | Win+E | session | dolphin, only with apps |
| Run dialog | Win+R | open, krunner is blocked | fuzzel, or ElTo's own drawer |

Note on the clipboard: `cliphist` only records what a watcher feeds it. Without a session autostart
entry running `wl-paste --watch cliphist store`, Win+V opens an empty history. That entry is part of
the shortcut, not an optional extra.

## 12. Dependencies per page

Read live from archlinux.org on 2026-12-01. "In lists" means the package is already in
`elto-packages/lists/` on main.

| Page | Needs | In lists | What breaks without it |
|---|---|---|---|
| Display | kscreen | no | no supported way to read or apply outputs |
| Display | colord | no | no ICC profile list or assignment |
| Display | brightnessctl | commented out | no brightness control at all |
| Display | geoclue | no, owner decision | no sunset to sunrise, no automatic time zone |
| Sound | pipewire, pipewire-pulse, pipewire-alsa, wireplumber | yes | no audio |
| Sound | pipewire-audio | no | paired headset never appears as a sink, no A2DP codecs |
| Network | networkmanager, which pulls wpa_supplicant and mobile-broadband-provider-info | yes | no Wi-Fi |
| Bluetooth | bluez | yes | no Bluetooth state at all |
| Bluetooth | bluez-utils | commented out | every pair, connect and forget action fails |
| Bluetooth | bluez-obex | no | no file transfer |
| Appearance | breeze, breeze-icons, plasma-integration, fonts | yes | unthemed apps and icons |
| Time and language | systemd, tzdata | yes | no clock or timezone control |
| Time and language | xkeyboard-config | no, needs a reverse-dep check | no layout list or layout switching |
| Default apps | xdg-utils | no | no open-with, no MIME queries |
| Default apps | shared-mime-info, desktop-file-utils | free via gtk3 | no MIME database or desktop cache |
| Startup apps | dex, or session-side autostart | no | entries listed but never started |
| Accessibility | orca, speech-dispatcher, espeak-ng | no | no screen reader |
| Accessibility | plasma-keyboard | no | no on-screen keyboard |
| Accessibility | at-spi2-core | free via gtk3 | no accessibility bus |
| About and logs | pciutils, mesa-demos, vulkan-tools, pacman-contrib | yes | thinner doctor report |

Architecture flag that belongs to the packages track, not to a page: `plasma-integration`, which is
in 10-session, hard-depends on `xdg-desktop-portal-kde`, and that hard-depends on
`plasma-workspace`. Both verified today at 6.8.3. The current ISO therefore already installs
`plasma-workspace`, which `AVOIDED.md` says must never be installed. Either `plasma-integration`
goes, and KDE apps lose the Qt platform theme, or the rule becomes "installed but never started".
That is the owner's call.

## 13. Open owner decisions

1. flatpak: it decides whether the Store page exists and whether flatpak apps can appear in
   Default apps.
2. geoclue: it decides sunset to sunrise for the night light and automatic time zone.
3. `plasma-integration` pulling `plasma-workspace`, see section 12.
4. Sticky keys and slow keys have no non-Plasma path today.
5. The run dialog: fuzzel, ElTo's own drawer, or nothing.
6. Dock option names must match the Theme track's `theme.json` keys.

## 14. Verification

- **L0, spec only**: no page in this document is implemented, built or VM-tested.
- **Package names and dependency chains**: verified live against archlinux.org on 2026-12-01,
  Plasma 6.8.3, core and extra, no AUR.
- **Arabic labels**: written, not reviewed by a native reviewer. The existing `ar_EG` strings in
  `i18n.json` were matched for tone and terminology.
- **Not checked, needs a VM before the page is written**: the exact `kscreen-doctor -j` fields for
  HDR and color profile, the KWin `NightColor` key names, the orca start and stop path, and how
  `plasma-keyboard` is activated in a KWin-only session.
- **Not available to me**: the Windows catalogue, the macOS study and the KDE coverage documents.
  The row sets above come from the standard Windows 11 Settings pages, macOS System Settings and
  KDE System Settings coverage as I know them, plus this repository. If those three documents exist
  as files, send them and I will reconcile row by row.
