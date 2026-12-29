"""Window titles use the names in our menu ("Files", not "Dolphin").

KDE apps look up their own name like any other text, so a tiny word list is all
it takes. Only for US English: other languages keep their own lists.
"""
import struct
import sys
from pathlib import Path

NAMES = {
    "dolphin": ("Dolphin", "Files"), "kwrite": ("KWrite", "Notes"), "gwenview": ("Gwenview", "Photos"),
    "okular": ("Okular", "PDF Reader"), "elisa": ("Elisa", "Music"), "kolourpaint": ("KolourPaint", "Paint"),
    "konsole": ("Konsole", "Terminal"), "kcalc": ("KCalc", "Calculator"), "ark": ("Ark", "Zip Files"),
    "kamoso": ("Kamoso", "Camera"), "filelight": ("Filelight", "Disk Space"), "kclock": ("KClock", "Clock"),
    "kweather": ("KWeather", "Weather"), "plasma-systemmonitor": ("System Monitor", "Task Manager"),
}
CONTEXTS = ("", "@title", "@title:window", "@title KAboutData::displayName", "@info:credit")


def catalog(old, new):
    words = {"": "Content-Type: text/plain; charset=UTF-8\nLanguage: en\nPlural-Forms: nplurals=2; plural=(n != 1);\n"}
    for c in CONTEXTS:
        words[f"{c}\x04{old}" if c else old] = new
    rows = sorted((k.encode(), v.encode()) for k, v in words.items())
    n, data, tables = len(rows), b"", ([], [])
    start = 28 + 16 * n
    for which in (0, 1):
        for row in rows:
            tables[which].append((len(row[which]), start + len(data)))
            data += row[which] + b"\0"
    head = struct.pack("<7I", 0x950412DE, 0, n, 28, 28 + 8 * n, 0, start)
    return head + b"".join(struct.pack("<2I", *t) for table in tables for t in table) + data


for app, (old, new) in NAMES.items():
    f = Path(sys.argv[1]) / f"{app}.mo"
    f.parent.mkdir(parents=True, exist_ok=True)
    f.write_bytes(catalog(old, new))
