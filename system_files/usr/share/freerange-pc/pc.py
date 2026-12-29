"""Files, first page: your folders and drives, and nothing that belongs to the system."""
import json
import os
import re
import shutil
import subprocess
from pathlib import Path

HERE = Path(__file__).resolve().parent
FOLDERS = (("Desktop", "DESKTOP", "folder-desktop"), ("Documents", "DOCUMENTS", "folder-documents"), ("Downloads", "DOWNLOAD", "folder-download"),
           ("Music", "MUSIC", "folder-music"), ("Pictures", "PICTURES", "folder-pictures"), ("Videos", "VIDEOS", "folder-videos"))
SYSTEM = re.compile(r"^/(boot|sysroot|usr|etc|ostree|var|run/(?!media)|home)?(/|$)|^\[SWAP\]$")


def folders():
    out = []
    for name, key, icon in FOLDERS:
        path = subprocess.run(["xdg-user-dir", key], capture_output=True, text=True).stdout.strip()
        if path and path != str(Path.home()) and Path(path).is_dir():
            out.append({"name": name, "icon": icon, "path": path})
    return out


def usage(path):
    try:
        u = shutil.disk_usage(path)
        return {"free": u.free, "total": u.total}
    except OSError:
        return {}


def drives():
    out = [{"name": "Main drive", "icon": "disk", "path": str(Path.home()), "device": "", **usage(Path.home())}]
    try:
        text = subprocess.run(["lsblk", "-J", "-b", "-o", "PATH,LABEL,FSTYPE,SIZE,MOUNTPOINTS,RM,HOTPLUG,TYPE,PARTTYPENAME"],
                              capture_output=True, text=True, timeout=10).stdout
        tree = json.loads(text)["blockdevices"]
    except (OSError, ValueError, KeyError, subprocess.TimeoutExpired):
        return out

    def walk(nodes, plugged=False):
        for n in nodes:
            movable = plugged or bool(n.get("rm")) or bool(n.get("hotplug"))
            yield n, movable
            yield from walk(n.get("children") or [], movable)

    for n, movable in walk(tree):
        kind, places = n.get("fstype"), [m for m in n.get("mountpoints") or [] if m]
        if (not kind or kind in ("swap", "crypto_LUKS", "LVM2_member", "linux_raid_member", "squashfs", "erofs", "BitLocker")
                or n["type"] == "loop" or any(SYSTEM.match(m) for m in places)
                or re.search(r"EFI|recovery|boot|reserved", n.get("parttypename") or "", re.I)):
            continue
        name = n.get("label") or ("Disc" if n["type"] == "rom" else "USB drive" if movable else "Drive")
        out.append({"name": name, "icon": "disc" if n["type"] == "rom" else "usb" if movable else "disk", "path": places[0] if places else "",
                    "device": n["path"], **(usage(places[0]) if places else {"total": int(n.get("size") or 0)})})
    return out


class Pc:
    CALLS = ("start", "open")

    def __init__(self, emit):
        self.shown, self.finished = {}, False

    def call(self, name, args):
        if name not in self.CALLS:
            raise ValueError("Unknown request")
        return getattr(self, name)(*args)

    def start(self):
        items = {"folders": folders(), "drives": drives()}
        self.shown = {i["device"] or i["path"]: i for part in items.values() for i in ({"device": "", **x} for x in part)}
        return items

    def open(self, key):
        item = self.shown.get(key)
        if not item:
            raise ValueError("That isn't there any more.")
        path = item["path"]
        if not path:
            done = subprocess.run(["udisksctl", "mount", "-b", item["device"]], capture_output=True, text=True, timeout=60, env=dict(os.environ, LC_ALL="C"))
            found = re.search(r" at (?:`)?(/.+?)['.]*\s*$", done.stdout)
            if not found:
                raise ValueError("That drive couldn't be opened.")
            path = found[1]
        subprocess.Popen(["dolphin", "--new-window", path], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
        self.finished = True        # the folder's window takes over from this one


def main():
    import window
    # Same taskbar button as the folder windows it opens
    return window.run("freerange-files", "Home", HERE / "index.html", Pc, size=(860, 560), smallest=(520, 380), desktop="org.kde.dolphin")
