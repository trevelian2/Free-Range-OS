#!/bin/bash
# Runs inside a pretend screen, signed in as a new user, and takes pictures.
exec > /shots/session.log 2>&1
export QT_LOGGING_RULES="*.debug=false" KWIN_SCREENSHOT_NO_PERMISSION_CHECKS=1
. /etc/profile.d/freerange-names.sh
shot() { sleep "${2:-2}"; timeout 30 spectacle -b -n -f -o "/shots/$1.png"; echo "shot $1: $?"; }
dbus-update-activation-environment --all
/usr/libexec/kactivitymanagerd & sleep 1
kded6 & sleep 2
/usr/libexec/freerange-first-login > /shots/first-login.log 2>&1 &
xdg-user-dirs-update
plasma-apply-colorscheme FreeRange; plasma-apply-desktoptheme freerange
plasmashell --no-respawn > /shots/plasmashell.log 2>&1 &
shot desktop 14
busctl --user call org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell activateLauncherMenu
shot start 4
busctl --user call org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell activateLauncherMenu; sleep 1
# the calendar: open it the way a shortcut would
W=$(busctl --user call org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell evaluateScript s 'panels().forEach(p => p.widgets("org.freerange.clock").forEach(w => { w.globalShortcut = "Meta+Alt+C"; print(w.id) }))' | tr -dc 0-9); sleep 2
busctl --user call org.kde.kglobalaccel /component/plasmashell org.kde.kglobalaccel.Component invokeShortcut s "activate widget $W"
shot calendar 3
busctl --user call org.kde.kglobalaccel /component/plasmashell org.kde.kglobalaccel.Component invokeShortcut s "activate widget $W"
export QTWEBENGINE_CHROMIUM_FLAGS="--disable-gpu" QT_QUICK_BACKEND=software
py() { /usr/bin/python3 -I -X faulthandler -c "import sys; sys.path[:0] = ['/usr/share/$1', '/usr/share/freerange']; import $2; sys.exit($2.main())"; }
py freerange-pc pc > /shots/pc.log 2>&1 & shot pc 10; pkill -f freerange-pc
kcmshell6 kcm_pulseaudio > /shots/kcm.log 2>&1 & shot settings 6; pkill kcmshell6
dolphin "$HOME" > /shots/dolphin.log 2>&1 & shot files 6; for n in $(busctl --user list --no-legend | grep -o "org.kde.dolphin-[0-9]*" | sort -u); do busctl --user call "$n" /MainApplication org.qtproject.Qt.QCoreApplication quit; done; sleep 2; grep -r . "$HOME/.local/state" > /shots/state.txt; pkill dolphin
py freerange-control control > /shots/control.log 2>&1 & shot control 8; pkill -f freerange-control
py freerange-store store > /shots/store.log 2>&1 & shot store 12; pkill -f freerange-store
kwrite > /dev/null 2>&1 & shot kwrite 5; pkill kwrite
sddm-greeter-qt6 --test-mode --theme /usr/share/sddm/themes/freerange > /shots/sddm.log 2>&1 & shot signin 6
pkill sddm-greeter
cp "$HOME/.local/share/user-places.xbel" /shots/places.xml; cp "$HOME/.config/plasma-org.kde.plasma.desktop-appletsrc" /shots/applets.txt; journalctl --version >/dev/null; echo finished
