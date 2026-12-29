"""Free Range Store: the part that does the work.

Apps come from Flathub and are handled by the system's own flatpak tool. This
file only reads the app list, runs flatpak, and reports back. No window code.
"""
import configparser
import gzip
import json
import os
import platform
import pty
import re
import shutil
import subprocess
import threading
import xml.etree.ElementTree as ET
from collections import deque
from pathlib import Path

HERE = Path(__file__).resolve().parent
FLATPAK_DIR = Path(os.environ.get("FR_FLATPAK_DIR", "/var/lib/flatpak"))
CACHE = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "freerange-store"
CONFIG = Path(os.environ.get("XDG_CONFIG_HOME", Path.home() / ".config")) / "freerange-store.json"
ARCH = platform.machine()
REMOTE = "flathub"
SHIPPED = Path(os.environ.get("FR_SHIPPED", "/usr/share/freerange-store/apps.json.gz"))  # so the first visit is instant
FORMAT = 1  # raise when the cached list changes shape

APP_ID = re.compile(r"^[A-Za-z_][\w-]*(\.[A-Za-z_][\w-]*)+$", re.ASCII)
LANG = "{http://www.w3.org/XML/1998/namespace}lang"
STORES = {
    "freerange": ("Free Range Store", "freerange-store.desktop"),
    "bazaar": ("Bazaar", "io.github.kolunmi.Bazaar.desktop"),
}


def check(app):
    if not isinstance(app, str) or not APP_ID.match(app):
        raise ValueError("That is not an app")
    return app


def run(*args, timeout=60):
    """Run a command and return what it printed. Never goes through a shell."""
    env = dict(os.environ, LC_ALL="C.UTF-8")
    return subprocess.run(args, capture_output=True, text=True, timeout=timeout, env=env)


# ---------------------------------------------------------------- the app list

def _plain(node, name):
    """The untranslated text of a child."""
    for child in node.findall(name):
        if LANG not in child.attrib and child.text:
            return child.text.strip()
    return ""


def _flow(node):
    return re.sub(r"\s+", " ", "".join(node.itertext())).strip()


def _description(node):
    out = []
    desc = next((d for d in node.findall("description") if LANG not in d.attrib), None)
    for part in desc if desc is not None else ():
        if LANG in part.attrib:
            continue
        if part.tag == "p":
            out.append(["p", _flow(part)])
        elif part.tag in ("ul", "ol"):
            out += [["li", _flow(li)] for li in part if LANG not in li.attrib]
    return [x for x in out if x[1]]


def _web(url):
    return url if url and url.startswith(("https://", "http://")) else ""


def _app(node):
    bundle = node.find("bundle[@type='flatpak']")
    ref = (bundle.text or "").strip().split("/") if bundle is not None else []
    if len(ref) != 4 or ref[0] != "app" or not APP_ID.match(ref[1]):
        return None
    name = _plain(node, "name")
    if not name:
        return None
    custom = {v.get("key"): (v.text or "").strip() for tag in ("custom", "metadata")
              for block in node.findall(tag) for v in block.findall("value")}
    dev = node.find("developer")
    maker = (_plain(dev, "name") if dev is not None else "") or _plain(node, "developer_name")
    shots = []
    for shot in node.findall("screenshots/screenshot"):
        sizes = [(int(i.get("width") or 0), _web((i.text or "").strip()))
                 for i in shot.findall("image") if LANG not in i.attrib]
        sizes = sorted(s for s in sizes if s[1])
        if sizes:
            # Big enough to look sharp, small enough to load fast
            shots.append(next((u for w, u in sizes if w >= 750), sizes[-1][1]))
    release = node.find("releases/release")
    urls = {u.get("type"): _web((u.text or "").strip()) for u in node.findall("url")}
    return {
        "id": ref[1],
        "name": name,
        "summary": _plain(node, "summary"),
        "maker": maker,
        "verified": custom.get("flathub::verification::verified") == "true",
        "site": custom.get("flathub::verification::website", ""),
        "free": not re.search(r"proprietary", _plain(node, "project_license"), re.I),
        "cats": [c.text for c in node.findall("categories/category") if c.text],
        "words": [k.text for k in node.findall("keywords/keyword") if k.text and LANG not in k.attrib],
        "about": _description(node),
        "shots": shots[:8],
        "version": release.get("version", "") if release is not None else "",
        "home": urls.get("homepage", ""),
        "help": urls.get("help", "") or urls.get("bugtracker", ""),
    }


def parse(stream):
    apps = {}
    for _, node in ET.iterparse(stream):
        if node.tag != "component":
            continue
        if node.get("type") in ("desktop", "desktop-application"):
            app = _app(node)
            if app:
                apps[app["id"]] = app
        node.clear()
    return apps


def list_dir():
    return FLATPAK_DIR / "appstream" / REMOTE / ARCH / "active"


def load_apps():
    """Every app on Flathub, from the copy flatpak keeps on this PC."""
    source = next((p for p in (list_dir() / "appstream.xml.gz", list_dir() / "appstream.xml") if p.exists()), None)
    if source is None:
        return {}
    stamp = f"{FORMAT}:{source.resolve()}:{source.stat().st_mtime_ns}"
    saved = CACHE / "apps.json"
    try:
        data = json.loads(saved.read_text())
        if data["stamp"] == stamp:
            return data["apps"]
    except (OSError, ValueError, KeyError, TypeError):
        pass
    with (gzip.open if source.suffix == ".gz" else open)(source, "rb") as f:
        apps = parse(f)
    try:
        CACHE.mkdir(parents=True, exist_ok=True)
        part = saved.with_suffix(".new")
        part.write_text(json.dumps({"stamp": stamp, "apps": apps}))
        part.replace(saved)
    except OSError:
        pass
    return apps


# --------------------------------------------------------- what an app can use

FOLDERS = {
    "xdg-documents": "Documents", "xdg-download": "Downloads", "xdg-pictures": "Pictures",
    "xdg-music": "Music", "xdg-videos": "Videos", "xdg-desktop": "Desktop",
}


def permissions(metadata):
    """Turn flatpak's permission list into sentences a person can judge."""
    ini = configparser.RawConfigParser(strict=False, interpolation=None)
    ini.optionxform = str
    try:
        ini.read_string(metadata)
    except configparser.Error:
        return None
    if not ini.has_section("Context"):
        return []
    get = lambda key: [x for x in ini.get("Context", key, fallback="").split(";") if x and not x.startswith("!")]
    out = []
    files, folders = get("filesystems"), []
    whole = {f.partition(":")[0]: f.partition(":")[2] for f in files}
    everything = [m for f, m in whole.items() if f in ("host", "home", "~", "/")]
    if everything:
        out.append(["files", "Open your files" if all(m == "ro" for m in everything) else "Open and change your files"])
    else:
        folders = [n for key, n in FOLDERS.items() if any(f.split("/")[0] == key for f in whole)]
        if folders:
            out.append(["files", "Use these folders: " + ", ".join(folders)])
    if "network" in get("shared"):
        out.append(["web", "Use the internet"])
    if "all" in get("devices"):
        out.append(["device", "Use your camera, controllers and other devices"])
    elif "input" in get("devices"):
        out.append(["device", "Use game controllers"])
    sockets = get("sockets")
    if "pulseaudio" in sockets:
        out.append(["sound", "Play sound and use the microphone"])
    if "cups" in sockets:
        out.append(["print", "Print"])
    if "x11" in sockets and "fallback-x11" not in sockets:
        out.append(["screen", "See other open windows (older apps need this)"])
    if "session-bus" in sockets or "system-bus" in sockets:
        out.append(["system", "Control other parts of the system"])
    return out


# ------------------------------------------------------------------ the store

def explain(text):
    """A short reason for a failed install, in plain words."""
    low = text.lower()
    if re.search(r"resolve|could ?n.t connect|network|timed? ?out|unreachable|offline", low):
        return "The internet connection dropped. Check it and try again."
    if re.search(r"no space|not enough (disk )?space", low):
        return "There isn't enough free space on this PC."
    if re.search(r"not allowed|not authorized|permission denied|authentication", low):
        return "Someone who manages this PC needs to approve this."
    return "Something went wrong. Try again in a minute."


class Store:
    def __init__(self, emit):
        self.emit = emit                    # emit(name, data) tells the window
        self.apps = {}
        self.stale = False
        self.picks = json.loads((HERE / "picks.json").read_text())
        self.queue, self.job, self.proc = deque(), None, None
        self.lock = threading.Condition()
        threading.Thread(target=self._worker, daemon=True).start()

    # The window may call only these.
    CALLS = ("start", "status", "details", "install", "remove", "update", "update_all",
             "cancel", "open", "link", "stores", "set_store")

    def call(self, name, args):
        if name not in self.CALLS:
            raise ValueError("Unknown request")
        return getattr(self, name)(*args)

    def start(self):
        self.apps = load_apps()
        if not self.apps:
            try:
                with gzip.open(SHIPPED) as f:
                    self.apps = json.load(f)
                self.stale = True           # settled() gets the current list
            except (OSError, ValueError):
                self._fetch()
        icons = list_dir() / "icons"
        light = []
        for a in self.apps.values():
            if a["id"] in self.picks["hide"]:
                continue
            icon = next((p for p in (icons / s / f"{a['id']}.png" for s in ("128x128", "64x64")) if p.exists()), None)
            light.append({k: a[k] for k in ("id", "name", "summary", "maker", "verified", "cats", "words")}
                         | {"icon": icon.as_uri() if icon else f"https://dl.flathub.org/repo/appstream/x86_64/icons/128x128/{a['id']}.png"})
        light.sort(key=lambda a: a["name"].lower())
        return {"apps": light, "picks": self.picks, "status": self.status()}

    def arrive(self, text):
        """A link was opened, or another window asked for a page."""
        if text in ("library", "updates"):
            self.emit("goto", text)
        elif APP_ID.match(text):
            self.emit("show", text)

    def _fetch(self):
        run("flatpak", "update", "--appstream", "--system", REMOTE, timeout=300)
        self.apps = load_apps() or self.apps

    def settled(self):
        if self.stale:
            self.stale = False
            self._fetch()                   # shown the next time the store opens
        self.emit("updates", self.updates())

    def _builtin(self):
        """Apps that come with the OS itself, matched to their Flathub names."""
        return {app: d for app, d in self.picks["builtin"].items()
                if any((Path(base) / "applications" / d).exists() for base in ("/usr/share", os.environ.get("FR_SHARE", "/usr/share")))}

    def _installed(self):
        out = {}
        for line in run("flatpak", "list", "--app", "--columns=application,installation").stdout.splitlines():
            app, _, where = line.partition("\t")
            if APP_ID.match(app.strip()):
                out[app.strip()] = "user" if where.strip() == "user" else "system"
        return out

    def status(self):
        with self.lock:
            jobs = [{"id": j["id"], "kind": j["kind"], "progress": j["progress"]} for j in ([self.job] if self.job else []) + list(self.queue)]
        return {"installed": sorted(self._installed()), "builtin": sorted(self._builtin()), "jobs": jobs}

    def updates(self):
        found = run("flatpak", "remote-ls", "--updates", "--app", "--columns=application", timeout=120).stdout.split()
        return sorted({a for a in found if APP_ID.match(a)})

    def details(self, app):
        a = dict(self.apps[check(app)])
        a["size"], a["uses"] = "", None
        try:
            info = run("flatpak", "remote-info", "--system", REMOTE, app).stdout
            sizes = dict(re.findall(r"^\s*(Download|Installed)(?: Size)?:\s*(.+?)\s*$", info, re.M))
            a["size"] = sizes.get("Download", "").replace("\u00a0", " ")
            meta = run("flatpak", "remote-info", "--system", "--show-metadata", REMOTE, app)
            if meta.returncode == 0:
                a["uses"] = permissions(meta.stdout)
        except (OSError, subprocess.TimeoutExpired):
            pass
        return a

    # Installs run one at a time, in the order they were asked for.
    def _add(self, app, kind):
        check(app)
        if kind == "install" and app not in self.apps:
            raise ValueError("That app is not in the store")
        with self.lock:
            if not any(j["id"] == app for j in list(self.queue) + ([self.job] if self.job else [])):
                self.queue.append({"id": app, "kind": kind, "progress": 0, "stop": False})
                self.lock.notify()
        self.emit("status", self.status())

    def install(self, app): self._add(app, "install")
    def remove(self, app): self._add(app, "remove")
    def update(self, app): self._add(app, "update")

    def update_all(self):
        for app in self.updates():
            self._add(app, "update")

    def cancel(self, app):
        with self.lock:
            self.queue = deque(j for j in self.queue if j["id"] != app)
            if self.job and self.job["id"] == app:
                self.job["stop"] = True
                if self.proc:
                    self.proc.terminate()
        self.emit("status", self.status())

    def _worker(self):
        while True:
            with self.lock:
                while not self.queue:
                    self.lock.wait()
                self.job = self.queue.popleft()
                job = self.job
            try:
                error = self._do(job)
            except Exception as e:  # never let one bad install stop the rest
                error = explain(str(e))
            with self.lock:
                self.job = self.proc = None
            self.emit("done", {"id": job["id"], "kind": job["kind"], "error": "" if job["stop"] else error, "stopped": job["stop"]})
            self.emit("status", self.status())

    def _do(self, job):
        app = job["id"]
        where = "--" + self._installed().get(app, "system")
        cmd = {
            "install": ["flatpak", "install", "-y", "--system", REMOTE, app],
            "update": ["flatpak", "update", "-y", where, app],
            "remove": ["flatpak", "uninstall", "-y", where, app],
        }[job["kind"]]
        # flatpak only shows progress to a terminal, so give it one
        ours, theirs = pty.openpty()
        with self.lock:
            if job["stop"]:
                os.close(ours), os.close(theirs)
                return ""
            self.proc = proc = subprocess.Popen(cmd, stdin=subprocess.DEVNULL, stdout=theirs, stderr=theirs,
                                                env=dict(os.environ, LC_ALL="C.UTF-8", TERM="xterm"), start_new_session=True)
        os.close(theirs)
        text, shown = "", -1
        while True:
            try:
                chunk = os.read(ours, 4096)
            except OSError:
                break
            if not chunk:
                break
            text = (text + chunk.decode("utf-8", "replace"))[-6000:]
            step = progress(text)
            if step is not None and step > shown:
                shown = job["progress"] = step
                self.emit("progress", {"id": app, "progress": step})
        os.close(ours)
        return "" if proc.wait() == 0 else explain(text)

    # ------------------------------------------------------------ small things
    def open(self, app):
        check(app)
        builtin = self._builtin().get(app)
        if builtin:
            tool = next((t for t in (["gtk-launch"], ["kstart", "--application"]) if shutil.which(t[0])), ["gtk-launch"])
            cmd = tool + [builtin.removesuffix(".desktop")]
        else:
            cmd = ["flatpak", "run", app]
        subprocess.Popen(cmd, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)

    def link(self, app, which):
        url = self.apps[check(app)].get(which if which in ("home", "help") else "", "")
        if url:
            subprocess.Popen(["xdg-open", url], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)

    def stores(self):
        now = run("xdg-mime", "query", "default", "x-scheme-handler/appstream").stdout.strip()
        share = Path(os.environ.get("FR_SHARE", "/usr/share")) / "applications"
        return [{"key": k, "name": n, "on": d == now} for k, (n, d) in STORES.items() if (share / d).exists()]

    def set_store(self, key):
        name, desktop = STORES[key]
        run("xdg-mime", "default", desktop, "x-scheme-handler/appstream", "x-scheme-handler/flatpak+https",
            "application/vnd.flatpak.ref")
        # The other store is tucked out of the menu until someone chooses it
        mine = Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local/share")) / "applications"
        source = Path(os.environ.get("FR_SHARE", "/usr/share")) / "applications" / STORES["bazaar"][1]
        if key == "bazaar" and source.exists():
            mine.mkdir(parents=True, exist_ok=True)
            text = re.sub(r"^NoDisplay=.*\n", "", source.read_text(), flags=re.M)
            (mine / source.name).write_text(text)
        else:
            (mine / source.name).unlink(missing_ok=True)
        return self.stores()


def progress(text):
    """How far along flatpak is, 0-100, counting every part of the download."""
    last = re.findall(r"(?:Installing|Updating|Uninstalling)(?: (\d+)/(\d+))?[^%\r\n]*?(\d{1,3})%", text)
    if not last:
        return None
    part, parts, percent = last[-1]
    part, parts = int(part or 1), max(int(parts or 1), 1)
    return max(0, min(100, round(((part - 1) + int(percent) / 100) / parts * 100)))
