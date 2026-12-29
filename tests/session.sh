#!/bin/bash
# Runs inside a pretend screen, signed in as a new user, and takes pictures.
exec > /shots/session.log 2>&1
export QT_LOGGING_RULES="*.debug=false" KWIN_SCREENSHOT_NO_PERMISSION_CHECKS=1
shot() { sleep "${2:-2}"; timeout 30 spectacle -b -n -f -o "/shots/$1.png"; echo "shot $1: $?"; }
dbus-update-activation-environment --all
/usr/libexec/kactivitymanagerd & sleep 1
kded6 & sleep 2
/usr/libexec/freerange-first-login
plasmashell --no-respawn > /shots/plasmashell.log 2>&1 &
shot desktop 14
busctl --user call org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell activateLauncherMenu
shot start 4
busctl --user call org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell activateLauncherMenu; sleep 1
# the calendar: ask the clock to open the way a shortcut would
busctl --user call org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell evaluateScript s 'panels().forEach(p => p.widgets("org.freerange.clock").forEach(w => { w.globalShortcut = "Meta+Alt+C"; print(w.id + " " + w.type) }))'
time (freerange-pc > /shots/pc.log 2>&1 & for i in $(seq 60); do sleep .25; busctl --user list | grep -q nothing; done)
shot pc 1
kcmshell6 kcm_kscreen > /shots/kcm.log 2>&1 & shot settings 6
kill %4 2>/dev/null; pkill kcmshell6; pkill -f freerange-pc
dolphin "$HOME" > /shots/dolphin.log 2>&1 & shot files 6; pkill dolphin
freerange-control > /shots/control.log 2>&1 & shot control 8; pkill -f freerange-control
freerange-store > /shots/store.log 2>&1 & shot store 12; pkill -f freerange-store
kwrite > /dev/null 2>&1 & shot kwrite 5; pkill kwrite
sddm-greeter-qt6 --test-mode --theme /usr/share/sddm/themes/freerange > /shots/sddm.log 2>&1 & shot signin 6
pkill sddm-greeter
echo finished
