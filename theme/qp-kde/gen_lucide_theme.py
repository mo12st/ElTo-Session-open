#!/usr/bin/env python3
"""Build the KDE icon theme ElToLucide from Lucide (ISC). Stdlib only, data only (SVG + index.theme).
Usage: gen_lucide_theme.py <lucide-static/icons dir> <outdir>
Icons follow the color scheme (Breeze ColorScheme-Text stylesheet). Names not mapped fall back to Breeze (Inherits)."""
import os, re, sys
SRC, OUT = sys.argv[1], sys.argv[2]
M = {  # context -> {freedesktop name: lucide name}
 "actions": {"document-open":"folder-open","document-save":"save","document-save-as":"save","document-new":"file-plus","document-print":"printer",
  "edit-copy":"copy","edit-cut":"scissors","edit-paste":"clipboard-paste","edit-delete":"trash-2","edit-undo":"undo-2","edit-redo":"redo-2","edit-find":"search",
  "edit-clear":"x","edit-rename":"pencil","list-add":"plus","list-remove":"minus","go-next":"chevron-right","go-previous":"chevron-left","go-up":"chevron-up",
  "go-down":"chevron-down","go-home":"house","view-refresh":"refresh-cw","window-close":"x","application-exit":"log-out","configure":"settings",
  "help-about":"info","help-contents":"circle-help","dialog-ok":"check","dialog-cancel":"x","dialog-close":"x","dialog-ok-apply":"check","view-list-details":"list",
  "view-list-icons":"layout-grid","view-fullscreen":"maximize","zoom-in":"zoom-in","zoom-out":"zoom-out","media-playback-start":"play","media-playback-pause":"pause",
  "media-playback-stop":"square","media-skip-forward":"skip-forward","media-skip-backward":"skip-back","media-eject":"eject","system-shutdown":"power",
  "system-reboot":"rotate-ccw","system-suspend":"moon","system-lock-screen":"lock","system-log-out":"log-out","view-visible":"eye","view-hidden":"eye-off",
  "folder-new":"folder-plus","bookmark-new":"bookmark-plus","go-jump":"corner-down-right","text-wrap":"wrap-text","download":"download","document-export":"upload",
  "document-import":"download","mail-send":"send","mail-reply-sender":"reply","window-new":"app-window","tab-new":"plus","show-menu":"menu","overflow-menu":"ellipsis"},
 "places": {"folder":"folder","folder-open":"folder-open","user-home":"house","user-desktop":"monitor","folder-documents":"file-text","folder-download":"download",
  "folder-music":"music","folder-pictures":"image","folder-videos":"film","user-trash":"trash-2","network-workgroup":"network","folder-remote":"server"},
 "status": {"dialog-information":"info","dialog-warning":"triangle-alert","dialog-error":"circle-x","dialog-question":"circle-help","battery":"battery",
  "audio-volume-high":"volume-2","audio-volume-medium":"volume-1","audio-volume-low":"volume","audio-volume-muted":"volume-x","microphone-sensitivity-high":"mic",
  "microphone-sensitivity-muted":"mic-off","network-wireless":"wifi","network-wired":"cable","network-offline":"wifi-off","bluetooth-active":"bluetooth",
  "notification-active":"bell","notification-disabled":"bell-off","security-high":"shield-check","security-low":"shield-alert","object-locked":"lock","object-unlocked":"lock-open"},
 "devices": {"computer":"monitor","drive-harddisk":"hard-drive","drive-removable-media":"usb","media-optical":"disc-3","input-keyboard":"keyboard","input-mouse":"mouse",
  "printer":"printer","camera-photo":"camera","phone":"smartphone","audio-card":"speaker","video-display":"monitor","battery-full":"battery-full"},
 "categories": {"preferences-system":"settings","applications-system":"settings-2","applications-internet":"globe","applications-multimedia":"clapperboard",
  "applications-graphics":"palette","applications-office":"briefcase","applications-development":"code","applications-utilities":"wrench","applications-games":"gamepad-2",
  "preferences-desktop":"layout-dashboard"},
 "apps": {"preferences-desktop-theme":"palette","preferences-desktop-color":"palette","preferences-desktop-font":"type","preferences-desktop-display":"monitor",
  "preferences-desktop-sound":"volume-2","preferences-desktop-notification":"bell","preferences-desktop-keyboard":"keyboard","preferences-desktop-wallpaper":"image",
  "preferences-system-network":"network","preferences-system-bluetooth":"bluetooth","preferences-system-power-management":"battery-charging","preferences-system-time":"clock",
  "preferences-desktop-locale":"languages","preferences-desktop-accessibility":"accessibility","preferences-system-privacy":"shield-check","preferences-system-windows":"app-window",
  "utilities-terminal":"terminal","system-file-manager":"folder","accessories-text-editor":"file-pen","system-software-install":"package","system-search":"search"},
 "mimetypes": {"text-plain":"file-text","text-x-generic":"file-text","application-pdf":"file-text","image-x-generic":"image","audio-x-generic":"music",
  "video-x-generic":"film","application-zip":"file-archive","application-x-executable":"file-cog","inode-directory":"folder","unknown":"file","text-x-script":"file-code"}}
STYLE = ('<style type="text/css" id="current-color-scheme">.ColorScheme-Text{color:#202522;}</style>')
def build(lucide):
    p = os.path.join(SRC, lucide + ".svg")
    if not os.path.isfile(p): return None
    s = open(p).read()
    body = s[s.index(">", s.index("<svg")) + 1: s.rindex("</svg>")].strip()
    return ('<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24">%s'
            '<g class="ColorScheme-Text" fill="none" stroke="currentColor" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round">%s</g></svg>\n') % (STYLE, body)
made, missing = 0, []
dirs = []
for ctx, mp in M.items():
    d = os.path.join(OUT, "ElToLucide", "scalable", ctx); os.makedirs(d, exist_ok=True); dirs.append("scalable/" + ctx)
    for name, lu in mp.items():
        svg = build(lu)
        if svg is None: missing.append((name, lu)); continue
        open(os.path.join(d, name + ".svg"), "w").write(svg); made += 1
ctxname = {"actions": "Actions", "places": "Places", "status": "Status", "devices": "Devices", "categories": "Categories", "apps": "Applications", "mimetypes": "MimeTypes"}
idx = "[Icon Theme]\nName=ElTo Lucide\nComment=Lucide icons (ISC) for ElTo, follow the color scheme. Unmapped names fall back to Breeze.\nInherits=breeze,hicolor\nDirectories=%s\n\n" % ",".join(dirs)
for dd in dirs:
    ctx = dd.split("/")[1]
    idx += "[%s]\nSize=24\nMinSize=8\nMaxSize=512\nContext=%s\nType=Scalable\n\n" % (dd, ctxname[ctx])
open(os.path.join(OUT, "ElToLucide", "index.theme"), "w").write(idx)
open(os.path.join(OUT, "ElToLucide", "LICENSE-lucide.txt"), "w").write(open(os.path.join(SRC, "..", "LICENSE")).read())
print("icons", made, "missing", missing)
