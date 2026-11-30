echo "== about EN"
$S "bash /tmp/runctl.sh about"; shot /tmp/x0.ppm ar_about_en
$S 'mkdir -p ~/.config/elto; echo "{\"language\":\"ar_EG\"}" > ~/.config/elto/control.json'; sleep 3
shot /tmp/x1.ppm ar_about_ar
for p in appearance themes sound network bluetooth power; do
echo "== page $p AR"; $S "bash /tmp/runctl.sh $p"; shot /tmp/y_$p.ppm ar_$p
done
echo "== legacy value ar"
$S 'echo "{\"language\":\"ar\"}" > ~/.config/elto/control.json'; $S "bash /tmp/runctl.sh about"; shot /tmp/x2.ppm ar_about_legacy
$S 'rm -f ~/.config/elto/control.json'; $S "bash /tmp/runctl.sh about"
echo "== button click test (guess coordinates)"
shot /tmp/z0.ppm ar_btn_before
click 1000 400; sleep 2; shot /tmp/z1.ppm ar_btn_after1
$S 'cat ~/.config/elto/control.json 2>&1'
$S 'pkill -f elto-control/Main.qml'
echo done
