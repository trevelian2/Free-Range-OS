#!/bin/bash
# Makes a new user and runs the desktop on a pretend screen.
useradd -m -c "Ryan Test" -G wheel ryan
mkdir -p /shots /run/user/1000 && chown ryan /shots /run/user/1000 && chmod 700 /run/user/1000
mkdir -p /run/dbus && dbus-daemon --system --fork
/usr/libexec/accounts-daemon & /usr/lib/polkit-1/polkitd --no-debug &
install -m755 /tests/session.sh /usr/local/bin/session-test 2>/dev/null || install -Dm755 /tests/session.sh /tmp/session-test
S=$(command -v session-test || echo /tmp/session-test)
cd /home/ryan 2>/dev/null || cd /var/home/ryan
chmod a+rw /dev/dri/* 2>/dev/null; ls -la /dev/dri
runuser -u ryan -- env HOME="$(getent passwd ryan | cut -d: -f6)" XDG_RUNTIME_DIR=/run/user/1000 XDG_SESSION_TYPE=wayland XDG_CURRENT_DESKTOP=KDE KDE_FULL_SESSION=true KDE_SESSION_VERSION=6 \
    XDG_CONFIG_DIRS=/etc/xdg:/usr/share/kde-settings/kde-profile/default/xdg LIBGL_ALWAYS_SOFTWARE=1 QTWEBENGINE_DISABLE_SANDBOX=1 KWIN_SCREENSHOT_NO_PERMISSION_CHECKS=1 LANG=en_US.UTF-8 TZ=America/Chicago \
    timeout 240 dbus-run-session kwin_wayland --virtual --width 1440 --height 900 --no-lockscreen --exit-with-session "$S" > /shots/kwin.log 2>&1
coredumpctl list 2>/dev/null; echo "ended $?"; ls -la /shots
