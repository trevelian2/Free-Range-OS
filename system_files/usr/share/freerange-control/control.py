"""Control Panel: a plain list of settings. Each one opens on its own, in its own window."""
import json
import os
import re
import shutil
import subprocess
from pathlib import Path

HERE = Path(__file__).resolve().parent
CONFIG = Path(os.environ.get("XDG_CONFIG_HOME", Path.home() / ".config")) / "freerange-control.json"
SHARE = Path(os.environ.get("FR_SHARE", "/usr/share")) / "applications"
VIEWS = ("small", "large", "category")


def modules():
    """The settings pages this PC has."""
    try:
        out = subprocess.run(["kcmshell6", "--list"], capture_output=True, text=True, timeout=20).stdout
    except (OSError, subprocess.TimeoutExpired):
        return set()
    return set(re.findall(r"^\s*(kcm_[\w-]+)", out, re.M))


def start(*cmd):
    subprocess.Popen(cmd, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)


class Panel:
    CALLS = ("start", "open", "view", "everything")

    def __init__(self, emit):
        self.emit = emit
        self.items = {}

    def call(self, name, args):
        if name not in self.CALLS:
            raise ValueError("Unknown request")
        return getattr(self, name)(*args)

    def start(self):
        have, shown = modules(), []
        for item in json.loads((HERE / "items.json").read_text()):
            # Page names change between versions, so take the first that exists
            for target in item.pop("open"):
                kind, _, what = target.partition(":")
                if (kind == "page" and what in have) or (kind == "app" and (SHARE / f"{what}.desktop").exists()) or kind == "store":
                    self.items[item["name"]] = (kind, what)
                    shown.append(item)
                    break
        try:
            view = json.loads(CONFIG.read_text())["view"]
        except (OSError, ValueError, KeyError, TypeError):
            view = "small"
        return {"items": sorted(shown, key=lambda i: i["name"].lower()), "view": view if view in VIEWS else "small"}

    def open(self, name):
        if name not in self.items:
            raise ValueError("That setting isn't on this PC.")
        kind, what = self.items[name]
        if kind == "page":
            start("kcmshell6", what)
        elif kind == "store":
            start("freerange-store", "--" + what)
        else:
            tool = ["gtk-launch"] if shutil.which("gtk-launch") else ["kstart", "--application"]
            start(*tool, what)

    def view(self, view):
        if view not in VIEWS:
            raise ValueError("Unknown view")
        CONFIG.parent.mkdir(parents=True, exist_ok=True)
        CONFIG.write_text(json.dumps({"view": view}))

    def everything(self):
        start("systemsettings")


def main():
    import window
    return window.run("freerange-control", "Control Panel", HERE / "index.html", Panel, size=(980, 640), smallest=(560, 420))
