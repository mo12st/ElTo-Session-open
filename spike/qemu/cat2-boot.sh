#!/bin
click 144 262; sleep 3
click 506 254; sleep 40; shot_n c_wf_after
click 144 292; sleep 3
click 506 215; sleep 40; shot_n c_cs_after
click 144 320; sleep 3
click 506 215; sleep 40; shot_n c_ic_after
click 144 350; sleep 3
click 506 215; sleep 40; shot_n c_cu_after
click 144 408; sleep 3
click 506 254; sleep 40; shot_n c_wp_after
click 144 436; sleep 3
click 506 215; sleep 40; shot_n c_so_after
click 144 466; sleep 3
click 506 215; sleep 40; shot_n c_kv_after
click 863 64; sleep 3; shot_n c_installed
$S 'python3 - <<EOP
import json;d=json.load(open("/home/dev/.local/share/elto/worlds/installed.json"))
for i in d["items"]: print("REG",i["category"],i["key"],i.get("title"))
EOP'
click 974 306; sleep 14; shot_n t0
click 974 376; sleep 14; shot_n t1
click 974 446; sleep 14; shot_n t2
click 974 516; sleep 14; shot_n t3
click 974 586; sleep 14; shot_n t4
click 974 656; sleep 14; shot_n t5
click 974 726; sleep 14; shot_n t6
$S 'echo "== CFG"; kreadconfig6 --file kwinrc --group org.kde.kdecoration2 --key theme; kreadconfig6 --file kdeglobals --group General --key ColorScheme; kreadconfig6 --file kdeglobals --group Icons --key Theme; kreadconfig6 --file kcminputrc --group Mouse --key cursorTheme; cat ~/.config/Kvantum/kvantum.kvconfig 2>&1 | head -3; cat ~/.config/elto/theme.json 2>&1 | head -30; ls ~/.local/share/aurorae/themes ~/.local/share/color-schemes ~/.local/share/icons ~/.local/share/sounds ~/.config/Kvantum 2>&1 | head -30'
