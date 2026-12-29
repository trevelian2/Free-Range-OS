"""Free Range Store: starts the window. The page is index.html, the work is in backend.py."""
import configparser
import re
import sys
from pathlib import Path
from urllib.parse import unquote, urlsplit

import backend
import window


def app_from(args):
    """What to show first: a page, or the app a link or Flathub file points to."""
    for a in args:
        if a in ("--library", "--updates"):
            return a[2:]
        found = (re.match(r"^appstream:(?://)?([\w.-]+?)(?:\.desktop)?/?$", a, re.ASCII)
                 or re.match(r"^flatpak\+https://dl\.flathub\.org/repo/appstream/([\w.-]+)\.flatpakref$", a, re.ASCII))
        app = found[1] if found else ""
        if a.endswith(".flatpakref") and not found:
            ini = configparser.RawConfigParser(strict=False)
            try:
                ini.read(unquote(urlsplit(a).path) if a.startswith("file:") else a)
                ref = ini["Flatpak Ref"]
                if ref.get("Url", "").startswith("https://dl.flathub.org/"):
                    app = ref.get("Name", "")
            except (configparser.Error, KeyError, UnicodeDecodeError):
                pass
            app = app or "not.in.store"     # says so, rather than doing nothing
        if backend.APP_ID.match(app):
            return app
    return ""


def main():
    return window.run("freerange-store", "Free Range Store", Path(__file__).resolve().parent / "index.html",
                      backend.Store, app_from(sys.argv[1:]), size=(1200, 760), web_pictures=True)
