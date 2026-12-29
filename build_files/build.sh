#!/bin/bash
# Turns a Bazzite image into Free Range OS. Runs while GitHub builds the OS.
set -ouex pipefail

# Copy our files (theme, wallpaper, icons, desktop layout) into the OS
cp -avf "/ctx/system_files"/. /

# GitHub uploads can lose the "this is a program" mark, so set it here
chmod 755 /usr/bin/freerange-{store,control,files} /usr/libexec/freerange-{first-login,set-picture}

# Make our desktop the default for new users
sed -i 's/^LookAndFeelPackage=.*/LookAndFeelPackage=org.freerange.desktop/' /etc/xdg/kdeglobals
grep -q '^LookAndFeelPackage=org.freerange.desktop$' /etc/xdg/kdeglobals

# Tools for our artwork, and the toolkit our store window uses
dnf5 -y install librsvg2-tools python3-numpy python3-pillow python3-pyqt6-webengine \
    rsms-inter-fonts aurorae sddm sddm-wayland-plasma plymouth-plugin-two-step

# A web browser. It needs a video helper that matches the one Bazzite has, from
# sources Bazzite keeps switched off, so allow those for this one step.
dnf5 -y install --enable-repo='fedora-multimedia*' --enable-repo=fedora-cisco-openh264 firefox

# Everyday apps, built in so they work from the first minute with no download
dnf5 -y install gwenview okular kcalc kolourpaint vlc thunderbird elisa-player kamoso kclock kweather \
    libreoffice-writer libreoffice-calc libreoffice-impress libreoffice-kf6

# Icons, at every size
for art in /ctx/art/*.svg; do
    for s in 16 22 24 32 48 64 128 256 512; do
        d="/usr/share/icons/hicolor/${s}x${s}/apps"
        mkdir -p "$d"
        rsvg-convert -w "$s" -h "$s" "$art" -o "$d/$(basename "$art" .svg).png"
    done
done
mkdir -p /usr/share/pixmaps
rsvg-convert -w 256 -h 256 /ctx/art/freerange-menu.svg -o /usr/share/pixmaps/freerange-logo.png
rm -f /usr/share/icons/hicolor/scalable/apps/freerange-menu.svg

# Wallpaper, sign-in picture and store banner, painted by our own script
python3 /ctx/wallpaper.py /tmp/art
WALLS=/usr/share/wallpapers/FreeRange
rm -f "$WALLS"/contents/images/* "$WALLS/login.png"
install -Dm644 /tmp/art/wallpaper.jpg "$WALLS/contents/images/3840x2160.jpg"
install -Dm644 /tmp/art/login.jpg "$WALLS/login.jpg"
install -Dm644 /tmp/art/small.jpg /usr/share/freerange-store/hero.jpg

# Title bars and startup animation
python3 /ctx/make_theme.py /tmp/theme
cp -r /tmp/theme/aurorae /tmp/theme/plymouth /usr/share/
rsvg-convert -w 200 -h 200 /ctx/art/freerange-menu.svg -o /usr/share/plymouth/themes/freerange/watermark.png

# Sign-in and lock screens
systemctl disable plasmalogin.service || true
systemctl enable --force sddm.service
chmod 755 /usr/libexec/freerange-setup
systemctl enable freerange-setup.service
touch /etc/plasma-setup-done             # our installer already asked
rm -f /etc/sddm.conf
if [[ -f /etc/xdg/kscreenlockerrc ]]; then
    sed -i -E "s#^(Preview)?Image=.*#\\1Image=$WALLS/contents/images/3840x2160.jpg#" /etc/xdg/kscreenlockerrc
fi

# The browser's file name differs between versions, so fill in the real one
BROWSER=org.mozilla.firefox.desktop
[[ -f "/usr/share/applications/$BROWSER" ]] || BROWSER=firefox.desktop
[[ -f "/usr/share/applications/$BROWSER" ]]
LAYOUT=/usr/share/plasma/look-and-feel/org.freerange.desktop/contents/layouts/org.kde.plasma.desktop-layout.js
START=/usr/share/plasma/plasmoids/org.freerange.start/contents/config/main.xml
MAIL=net.thunderbird.Thunderbird.desktop
[[ -f "/usr/share/applications/$MAIL" ]] || MAIL="$(basename "$(ls /usr/share/applications/*hunderbird*.desktop | head -1)")"
sed -i -e "s/__BROWSER__/$BROWSER/" -e "s/__MAIL__/$MAIL/" "$LAYOUT" "$START" /etc/xdg/mimeapps.list
sed -i "s/\"org.mozilla.firefox.desktop\"/\"$BROWSER\"/" /usr/share/freerange-store/picks.json
if grep -qE "__(BROWSER|MAIL)__" "$LAYOUT" "$START" /etc/xdg/mimeapps.list; then exit 1; fi

# One store out of the box. Bazaar stays as a backup: hidden from the menu until
# someone picks it in the store's settings.
BAZAAR=/usr/share/applications/io.github.kolunmi.Bazaar.desktop
if [[ -f "$BAZAAR" ]]; then
    sed -i -e '/^NoDisplay=/d' -e '0,/^\[Desktop Entry\]$/s//&\nNoDisplay=true/' "$BAZAAR"
fi
if [[ -f /usr/share/ublue-os/bazaar/content.yaml ]]; then
    cp /usr/share/freerange/bazaar-content.yaml /usr/share/ublue-os/bazaar/content.yaml
fi
# Our Control Panel is the way into settings. KDE's own is still there, behind
# its "Advanced settings" button, but not in the menu.
SETTINGS=/usr/share/applications/systemsettings.desktop
if [[ -f "$SETTINGS" ]]; then
    sed -i -e '/^NoDisplay=/d' -e '0,/^\[Desktop Entry\]$/s//&\nNoDisplay=true/' "$SETTINGS"
fi

# Stop the build here if the store or the Control Panel can't start
python3 -I -c 'import sys; sys.path[:0] = ["/usr/share/freerange-store", "/usr/share/freerange-control", "/usr/share/freerange-pc", "/usr/share/freerange"]; import window, backend, store, control, pc'
command -v kcmshell6
command -v flatpak
rm -rf /usr/share/freerange{,-store,-control,-pc}/__pycache__

# Call apps what they do. Their own names still work in search.
call() {     # file, name, icon
    local f="/usr/share/applications/$1" was
    [[ -f "$f" ]] || { echo "NOTE: no $1 to rename"; return 0; }
    was="$(sed -n 's/^Name=//p' "$f" | head -1)"
    # Only the first section: the ones after it are the right-click choices
    sed -i -e '1,/^\[Desktop Action/{/^\(Name\|GenericName\|Keywords\)\[/d;/^GenericName=/d;/^Icon=/d;s/^Name=.*/Name='"$2"'\nIcon='"$3"'\nGenericName='"$was"'/}' "$f"
    grep -q '^Keywords=' "$f" || sed -i "0,/^GenericName=/s//Keywords=$was;\nGenericName=/" "$f"
}
call org.kde.dolphin.desktop     Files      org.kde.dolphin
call "$BROWSER"                  Web        freerange-web
call "$MAIL"                     Mail       freerange-mail
call org.kde.gwenview.desktop    Photos     freerange-photos
call org.kde.elisa.desktop       Music      freerange-music
call vlc.desktop                 Videos     freerange-videos
call org.kde.kwrite.desktop      Notes      freerange-notes
call org.kde.kcalc.desktop       Calculator freerange-calculator
call org.kde.kolourpaint.desktop Paint      freerange-paint
call org.kde.kamoso.desktop      Camera     freerange-camera
call org.kde.kclock.desktop      Clock      freerange-clock
call org.kde.kweather.desktop    Weather    freerange-weather
call org.kde.plasma-systemmonitor.desktop "Task Manager" freerange-tasks
sed -i -e 's/^Exec=dolphin.*/Exec=freerange-files %u/' -e '/^DBusActivatable=/d' /usr/share/applications/org.kde.dolphin.desktop
call org.kde.ark.desktop         "Zip Files"       org.kde.ark
call org.kde.konsole.desktop     Terminal          utilities-terminal
call org.kde.spectacle.desktop   Screenshot        org.kde.spectacle
call org.kde.filelight.desktop   "Disk Space"      org.kde.filelight
call org.gnome.DiskUtility.desktop "Disk Management" org.kde.partitionmanager
call org.kde.plasma.emojier.desktop Emoji          preferences-desktop-emoticons
call org.kde.kdeconnect.app.desktop "Phone Link"   kdeconnect
call org.kde.okular.desktop      "PDF Reader"      org.kde.okular
call org.kde.krdc.desktop        "Remote Desktop"  krdc
call libreoffice-writer.desktop  Writer            libreoffice-writer
call libreoffice-calc.desktop    Spreadsheets      libreoffice-calc
call libreoffice-impress.desktop Presentations     libreoffice-impress

# Tools for people who tinker stay installed but out of the menu
for f in bbrew btop btrfs-assistant cardwire-gui nvtop discourse bazzite-documentation bazzite-steam-bpm \
         com.gerbilsoft.rom-properties.rp-config input-remapper-gtk io.github.rfrench3.bazzite-updater waydroid-container-restart \
         waydroid.app.install waydroid.market Waydroid webapp-manager yad-icon-browser org.kde.kjournaldbrowser org.kde.kdebugsettings \
         org.kde.kinfocenter org.kde.kmenuedit org.kde.khelpcenter org.kde.kwalletmanager org.kde.krfb org.kde.krfb.virtualmonitor \
         org.kde.knetattach org.kde.plasma-interactiveconsole org.kde.klipper org.kde.kfind org.kde.kfontview org.kde.kate orca \
         org.kde.gwenview_importer org.kde.kcolorschemeeditor libreoffice-startcenter firewall-config org.kde.akonadi.configdialog \
         org.freedesktop.IBus.Setup org.kde.kdeconnect.sms net.lutris.Lutris1 org.kde.vpnimport \
         ibus-setup-{anthy,chewing,hangul,libbopomofo,libpinyin,m17n,tb,typing-booster}; do
    f="/usr/share/applications/$f.desktop"
    if [[ -f "$f" ]]; then
        sed -i -e '/^NoDisplay=/d' -e '0,/^\[Desktop Entry\]$/s//&\nNoDisplay=true/' "$f"
    fi
done

# Settings people coming from Windows expect. All can be changed in Settings.
preset() {
    for dir in /etc/xdg /usr/share/kde-settings/kde-profile/default/xdg; do
        kwriteconfig6 --file "$dir/$1" --group "$2" --key "$3" "$4"
    done
}
preset kcminputrc  Keyboard        NumLock        0              # Num Lock on
preset ksplashrc   KSplash         Engine         KSplashQML
preset ksplashrc   KSplash         Theme          org.freerange.desktop
preset kdeglobals  KDE             SingleClick    false          # double-click opens
preset kwinrc      Effect-overview BorderActivate 9              # no surprise in the top left corner
preset ksmserverrc General         loginMode      emptySession   # start clean after a restart

# One look everywhere: smaller type and tighter buttons shrink every window's
# header, buttons and footer, not just our own apps.
F="-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
preset kdeglobals General font                 "Inter,9,$F"
preset kdeglobals General menuFont             "Inter,9,$F"
preset kdeglobals General toolBarFont          "Inter,9,$F"
preset kdeglobals General smallestReadableFont "Inter,8,$F"
preset kdeglobals WM      activeFont           "Inter,9,$F"
preset kdeglobals General fixed                "Noto Sans Mono,9,$F"
preset kdeglobals KDE     ShowIconsOnPushButtons false
preset kdeglobals KDE     AnimationDurationFactor 0.6
preset kdeglobals Icons   Theme                FreeRange
preset kdeglobals "Toolbar style" ToolButtonStyleOtherToolbars NoText
preset kwinrc org.kde.kdecoration2 library org.kde.kwin.aurorae.v2
preset kwinrc org.kde.kdecoration2 theme   __aurorae__svg__FreeRange
preset kwinrc org.kde.kdecoration2 ButtonsOnLeft  M
preset kwinrc org.kde.kdecoration2 ButtonsOnRight IAX
preset kwinrc org.kde.kdecoration2 BorderSizeAuto false
preset kwinrc org.kde.kdecoration2 BorderSize     None
preset kdeglobals "Toolbar style" ToolButtonStyle IconOnly
preset breezerc Common OutlineIntensity OutlineLow
preset breezerc Style  MenuOpacity 100
preset dolphinrc General ShowFullPathInTitlebar false
preset dolphinrc General RememberOpenedTabs     false
preset dolphinrc General ShowStatusBar          FullWidth
preset dolphinrc IconsMode PreviewSize          64
preset kwriterc General "Show welcome view for new window" false
preset baloofilerc General "only basic indexing" true        # quicker first days

# Window titles say what is open, under the names our menu uses
python3 /ctx/names.py "/usr/share/locale/en_US@names/LC_MESSAGES"

# The store's list of apps, so its first visit doesn't wait for a download
if curl -fsSL --retry 3 --max-time 120 https://dl.flathub.org/repo/appstream/x86_64/appstream.xml.gz -o /tmp/apps.xml.gz; then
    HOME=/tmp python3 -c '
import sys, gzip, json
sys.path.insert(0, "/usr/share/freerange-store"); sys.dont_write_bytecode = True
import backend
with gzip.open("/tmp/apps.xml.gz") as f: apps = backend.parse(f)
assert len(apps) > 1000, len(apps)
with gzip.open("/usr/share/freerange-store/apps.json.gz", "wt") as f: json.dump(apps, f)
print("store apps:", len(apps))'
fi

# US English until someone picks another language, so dates and times look right
echo LANG=en_US.UTF-8 > /etc/locale.conf

# Steam opens when you open it, not on its own over a new desktop
{ grep -rliE '^Exec=.*steam' /etc/xdg/autostart /etc/skel/.config/autostart 2>/dev/null || true; } | tee /dev/stderr | xargs -r rm -f

# No Bazzite Portal: don't open it at sign-in, and keep it out of the menu
rm -f /etc/skel/.config/autostart/bazzite-portal.desktop \
      /etc/xdg/autostart/bazzite-portal-agent.desktop \
      /etc/xdg/autostart/bazzite-announcement.desktop
{ grep -rliE '^(Name=Bazzite Portal|Exec=.*(yafti|bazzite-portal))' /usr/share/applications || true; } | while read -r f; do
    sed -i -e '/^NoDisplay=/d' -e 's/^\[Desktop Entry\]$/&\nNoDisplay=true/' "$f"
done

# What the menu shows first
cat > /usr/share/kde-settings/kde-profile/default/xdg/kicker-extra-favoritesrc <<EOF
[General]
Prepend=$BROWSER;org.kde.dolphin.desktop;freerange-store.desktop;steam.desktop;freerange-control.desktop;
IgnoreDefaults=true
EOF

# Only the folders people know, no Templates, Public or Projects
if [[ -f /etc/xdg/user-dirs.defaults ]]; then sed -i -E '/^(TEMPLATES|PUBLICSHARE|PROJECTS)=/d' /etc/xdg/user-dirs.defaults; fi

# Icons on the desktop
mkdir -p /etc/skel/Desktop
sed /^NoDisplay=/d /usr/share/applications/freerange-pc.desktop > /etc/skel/Desktop/1-computer.desktop
chmod 755 /etc/skel/Desktop/1-computer.desktop
cat > "/etc/skel/Desktop/2-network.desktop" <<'EOF'
[Desktop Entry]
Type=Link
Name=Network
Icon=freerange-network
URL=remote:/
EOF
cat > "/etc/skel/Desktop/3-bin.desktop" <<'EOF'
[Desktop Entry]
Type=Link
Name=Trash
Icon=freerange-bin-full
EmptyIcon=freerange-bin
URL=trash:/
EOF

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
    -e 's/^PRETTY_NAME=.*/PRETTY_NAME="Free Range OS"/' \
    /usr/lib/os-release

# Let the desktop find the new menu icon
gtk-update-icon-cache -f /usr/share/icons/hicolor || true
gtk-update-icon-cache -f /usr/share/icons/FreeRange || true

# Startup: our logo instead of scrolling text. The startup image has to be made
# again to carry it, the same way Bazzite makes theirs.
sed -i -e 's/^Theme=.*/Theme=freerange/' /usr/share/plymouth/plymouthd.defaults
plymouth-set-default-theme freerange
KERNEL="$(ls /usr/lib/modules | sort -V | tail -1)"
mkdir -p "$(realpath -m /root)"
DRACUT_NO_XATTR=1 dracut --no-hostonly --kver "$KERNEL" --reproducible --add fido2 -f "/usr/lib/modules/$KERNEL/initramfs.img"
chmod 0600 "/usr/lib/modules/$KERNEL/initramfs.img"
lsinitrd "/usr/lib/modules/$KERNEL/initramfs.img" > /tmp/startup.txt
for f in watermark lock entry bullet throbber-0001; do grep -q "themes/freerange/$f.png" /tmp/startup.txt; done
