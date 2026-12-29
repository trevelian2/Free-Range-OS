# Free Range OS

**Uncage your PC.**

A desktop OS that feels familiar to people coming from Windows. Built on [Bazzite](https://bazzite.gg), so Steam, Proton and graphics drivers are already included.

This is an untested early prototype: **run it in a virtual machine, not on a PC you rely on.**

## How it gets built

1. **Build the OS** starts by itself when files in this repo change, and every Monday.
2. **Make the installer** is started by hand from the Actions tab, after step 1 has a green check. The ISO shows up at the bottom of that run's page.

## What to edit

| To change | Edit |
|---|---|
| Taskbar, menu button, pinned apps | `system_files/usr/share/plasma/look-and-feel/org.freerange.desktop/contents/layouts/` |
| App colors | `system_files/usr/share/color-schemes/FreeRange.colors` |
| Taskbar and menu colors | `system_files/usr/share/plasma/desktoptheme/freerange/colors` |
| Wallpaper | `system_files/usr/share/wallpapers/FreeRange/contents/images/` |
| Everything else | `build_files/build.sh` |

## Credits

Based on Bazzite and the Universal Blue image template (Apache 2.0). Color files are adapted from KDE's Breeze (LGPL). Not affiliated with Bazzite, Universal Blue, KDE, Fedora or Microsoft.

## Notice

Free Range OS is an independent project. It is not connected to or approved by
Microsoft or any other company. Windows and the app names mentioned here belong
to their owners and are used only to say what they are.
