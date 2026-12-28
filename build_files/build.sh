#!/bin/bash
# Turns a Bazzite image into Free Range OS. Runs while GitHub builds the OS.
set -ouex pipefail

# Copy our files (theme, wallpaper, icons, desktop layout) into the OS
cp -avf "/ctx/system_files"/. /

WALL=/usr/share/wallpapers/FreeRange/contents/images/3840x2160.png

# Make our desktop the default for new users
sed -i 's/^LookAndFeelPackage=.*/LookAndFeelPackage=org.freerange.desktop/' /etc/xdg/kdeglobals
grep -q '^LookAndFeelPackage=org.freerange.desktop$' /etc/xdg/kdeglobals

# Same wallpaper on the sign-in and lock screens
for f in /usr/lib/plasmalogin/defaults.conf /etc/xdg/kscreenlockerrc; do
    if [[ -f "$f" ]]; then
        sed -i -E "s#^(Preview)?Image=.*#\\1Image=${WALL}#" "$f"
    fi
done

# Ctrl+Shift+Esc opens the task manager, as it does in Windows
for f in /usr/share/applications/org.kde.plasma-systemmonitor.desktop \
         /usr/share/kglobalaccel/org.kde.plasma-systemmonitor.desktop; do
    if [[ -f "$f" && ! -L "$f" ]]; then
        sed -i 's/^X-KDE-Shortcuts=.*/X-KDE-Shortcuts=Meta+Esc,Ctrl+Shift+Esc/' "$f"
    fi
done

# Our name. ID stays "bazzite" on purpose: the installer and update tools use it.
sed -i -E \
    -e 's/^NAME=.*/NAME="Free Range OS"/' \
    -e 's/^PRETTY_NAME=.*/PRETTY_NAME="Free Range OS (prototype, based on Bazzite)"/' \
    /usr/lib/os-release

# Let the desktop find the new menu icon
gtk-update-icon-cache -f /usr/share/icons/hicolor || true
