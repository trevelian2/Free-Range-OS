"""Free Range OS setup: the page in front is index.html, this answers it."""
import json
import os
import re
import subprocess
import threading
import unicodedata
import zoneinfo
from pathlib import Path

import window

HERE = Path(__file__).resolve().parent
SMALLEST = 25_000_000_000
TAKEN = {"root", "bin", "daemon", "adm", "lp", "sync", "shutdown", "halt", "mail", "operator", "games", "ftp", "nobody",
         "dbus", "sddm", "polkitd", "chrony", "wheel", "users", "steam", "admin", "systemd", "audio", "video", "disk", "kvm", "render", "input"}


def login_for(name):
    """The short name behind the scenes: "Zoë Smith" becomes "zoe"."""
    plain = unicodedata.normalize("NFKD", name.split()[0] if name.split() else "").encode("ascii", "ignore").decode().lower()
    short = re.sub(r"[^a-z0-9]", "", plain).lstrip("0123456789")[:24] or "me"
    return short + "1" if short in TAKEN else short


def walk(node):
    yield node
    for c in node.get("children") or []:
        yield from walk(c)


def drives(tree=None):
    if tree is None:
        tree = json.loads(subprocess.run(
            ["lsblk", "-J", "-b", "-p", "-o", "NAME,TYPE,SIZE,MODEL,VENDOR,TRAN,RO,ROTA,FSTYPE,LABEL,PARTTYPENAME,MOUNTPOINTS"],
            capture_output=True, text=True, timeout=20).stdout)["blockdevices"]
    out = []
    for d in tree:
        inside = list(walk(d))
        if d["type"] != "disk" or d["ro"] or re.match(r"/dev/(zram|loop|sr|fd|nbd|ram)", d["name"]) or not d["size"]:
            continue
        if any(x.get("label") == "FREERANGE" or any(m and m.startswith("/run/initramfs") for m in x.get("mountpoints") or []) for x in inside):
            continue                        # the stick we are running from
        kinds = {(x.get("parttypename") or "").lower() for x in inside}
        parts = [x for x in inside[1:] if x["type"] == "part"]
        if any("microsoft reserved" in k or "windows recovery" in k for k in kinds) or any(x.get("fstype") == "BitLocker" for x in inside):
            holds = "Windows is on this drive"
        elif parts or d.get("fstype"):
            holds = "Has files or another system on it"
        else:
            holds = "Empty"
        maker = " ".join(((d.get("vendor") or "").strip() + " " + (d.get("model") or "").strip()).split())
        maker = re.sub(r"^ATA ", "", maker)
        usb = d.get("tran") == "usb"
        out.append({"path": d["name"], "name": maker or "Drive", "size": d["size"], "holds": holds,
                    "kind": "USB drive" if usb else "Hard drive" if d.get("rota") else "Fast drive (SSD)",
                    "ok": d["size"] >= SMALLEST, "usb": usb})
    return sorted(out, key=lambda d: (not d["ok"], d["usb"]))


def keyboards():
    out, on = [], False
    for line in Path("/usr/share/X11/xkb/rules/evdev.lst").read_text(errors="replace").splitlines():
        if line.startswith("!"):
            on = line.split()[1:] == ["layout"]
        elif on and line.strip():
            code, name = line.split(None, 1)
            if code != "custom":
                out.append([code, name])
    return sorted(out, key=lambda x: x[1])


class Setup:
    CALLS = ("start", "drives", "keyboard", "install", "restart", "off", "log")

    def __init__(self, emit):
        self.emit, self.busy = emit, False

    def call(self, name, args):
        if name not in self.CALLS:
            raise ValueError("Unknown request")
        return getattr(self, name)(*args)

    def start(self):
        zones = sorted(z for z in zoneinfo.available_timezones()
                       if re.match(r"(Africa|America|Antarctica|Asia|Atlantic|Australia|Europe|Indian|Pacific)/", z))
        return {"drives": drives(), "keyboards": keyboards(), "zones": zones}

    def drives(self):
        return drives()

    def keyboard(self, code):
        """Use it right away, so the password is typed the way it will be later."""
        if not re.fullmatch(r"[a-z]{2,8}", code):
            raise ValueError("Unknown keyboard")
        conf = Path.home() / ".config/kxkbrc"
        conf.parent.mkdir(exist_ok=True)
        conf.write_text(f"[Layout]\nLayoutList={code}\nUse=true\n")
        subprocess.run(["dbus-send", "--type=signal", "/Layouts", "org.kde.keyboard.reloadConfig"], timeout=10)

    def install(self, want):
        if self.busy:
            return
        name = re.sub(r"[:,\x00-\x1f]", " ", want["name"]).strip()[:60]
        pc = re.sub(r"[^A-Za-z0-9-]", "", want["pc"]).strip("-")[:40] or "My-PC"
        if not name or not want["password"] or "\n" in want["password"]:
            raise ValueError("Add a name and a password first.")
        if not any(d["path"] == want["disk"] and d["ok"] for d in drives()):
            raise ValueError("That drive isn't there any more. Pick it again.")
        job = {"disk": want["disk"], "name": name, "login": login_for(name), "pc": pc, "password": want["password"],
               "timezone": want["timezone"], "keyboard": want["keyboard"]}
        self.busy = True
        threading.Thread(target=self._work, args=(job,), daemon=True).start()

    def _work(self, job):
        last = {}
        try:
            p = subprocess.Popen([*os.environ.get("FR_INSTALL", "sudo -n /usr/libexec/freerange-install").split()],
                                 stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True)
            p.stdin.write(json.dumps(job) + "\n")
            p.stdin.close()
            for line in p.stdout:
                try:
                    last = json.loads(line)
                except ValueError:
                    continue
                self.emit("progress", last)
            p.wait()
        except OSError as e:
            print(e)
        self.busy = False
        if last.get("step") not in ("done", "failed"):
            self.emit("progress", {"step": "failed"})

    def log(self):
        try:
            return Path("/run/freerange-install.log").read_text(errors="replace")[-4000:]
        except OSError:
            return "Nothing was written down."

    def restart(self):
        subprocess.run(["sudo", "-n", "/usr/bin/systemctl", "reboot"])

    def off(self):
        subprocess.run(["sudo", "-n", "/usr/bin/systemctl", "poweroff"])


def main():
    return window.run("freerange-installer", "Free Range OS Setup", HERE / "index.html", Setup, full_screen=True)
