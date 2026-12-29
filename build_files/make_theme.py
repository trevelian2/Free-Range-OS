"""Draws the parts of the look that are pictures: window title bars and the startup animation."""
import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw

out = Path(sys.argv[1])

# ------------------------------------------------------------- title bars
bars = out / "aurorae/themes/FreeRange"
bars.mkdir(parents=True, exist_ok=True)
PAD, TITLE, RADIUS = 28, 32, 8          # shadow room, bar height, corner


def frame(prefix, bar, line, shadow, x0, corner=RADIUS, pad=PAD):
    """Nine pieces of a window frame, drawn in their own part of the sheet."""
    mid, e = 40, 1                       # stretch length, border width
    s = []
    grad = f"g{prefix or 'a'}"
    stops = "".join(f'<stop offset="{i / 8:.3f}" stop-color="#000" stop-opacity="{shadow * (1 - i / 8) ** 2.2:.3f}"/>' for i in range(9))
    for n, (a, b, c, d) in {"l": (1, 0, 0, 0), "r": (0, 0, 1, 0), "t": (0, 1, 0, 0), "b": (0, 0, 0, 1)}.items():
        s.append(f'<linearGradient id="{grad}{n}" x1="{a}" y1="{b}" x2="{c}" y2="{d}">{stops}</linearGradient>')
    L, T = x0 + pad + corner, pad + TITLE       # where the stretchy middle starts
    R, B = L + mid, T + mid
    r = corner + pad
    p = f"decoration-{prefix}"

    def group(name, x, y, w, h, body):
        s.append(f'<g id="{p}{name}"><rect x="{x}" y="{y}" width="{w}" height="{h}" fill="#000" fill-opacity="0"/>{body}</g>')

    def quarter(cx, cy, sx, sy):
        if not pad:
            return ""
        return f'<path d="M{cx} {cy}L{cx + sx * r} {cy}A{r} {r} 0 0 {1 if sx * sy > 0 else 0} {cx} {cy + sy * r}Z" fill="url(#{grad}k{"p" if sx > 0 else "n"}{"p" if sy > 0 else "n"})"/>'
    if pad:
        for sx, cx in ((1, R), (-1, L)):
            for sy, cy in ((-1, pad + corner),):
                k = f'{grad}k{"p" if sx > 0 else "n"}{"p" if sy > 0 else "n"}'
                s.append(f'<radialGradient id="{k}" gradientUnits="userSpaceOnUse" cx="{cx}" cy="{cy}" r="{r}">'
                         + "".join(f'<stop offset="{(corner + pad * i / 8) / r:.3f}" stop-color="#000" stop-opacity="{shadow * (1 - i / 8) ** 2.2:.3f}"/>' for i in range(9)) + "</radialGradient>")
        for n, cx in (("q", x0 + pad), ("w", R + corner)):
            s.append(f'<radialGradient id="{grad}{n}" gradientUnits="userSpaceOnUse" cx="{cx}" cy="{B + e}" r="{pad}">'
                     + "".join(f'<stop offset="{i / 8:.3f}" stop-color="#000" stop-opacity="{shadow * (1 - i / 8) ** 2.2:.3f}"/>' for i in range(9)) + "</radialGradient>")
    side_h = T - (pad + corner)
    # top corners: bar with a round corner, over the shadow
    group("topleft", x0, 0, pad + corner, T,
          quarter(L, pad + corner, -1, -1) + (f'<rect x="{x0}" y="{pad + corner}" width="{pad}" height="{side_h}" fill="url(#{grad}l)"/>' if pad else "")
          + f'<path d="M{x0 + pad} {T}V{pad + corner}A{corner} {corner} 0 0 1 {L} {pad}V{T}Z" fill="{line}"/><path d="M{x0 + pad + e} {T}V{pad + corner}A{corner - e} {corner - e} 0 0 1 {L} {pad + e}V{T}Z" fill="{bar}"/>')
    group("top", L, 0, mid, T, (f'<rect x="{L}" y="0" width="{mid}" height="{pad}" fill="url(#{grad}t)"/>' if pad else "")
          + f'<rect x="{L}" y="{pad}" width="{mid}" height="{TITLE}" fill="{line}"/><rect x="{L}" y="{pad + e}" width="{mid}" height="{TITLE - e}" fill="{bar}"/>')
    group("topright", R, 0, pad + corner, T,
          quarter(R, pad + corner, 1, -1) + (f'<rect x="{R + corner}" y="{pad + corner}" width="{pad}" height="{side_h}" fill="url(#{grad}r)"/>' if pad else "")
          + f'<path d="M{R + corner} {T}V{pad + corner}A{corner} {corner} 0 0 0 {R} {pad}V{T}Z" fill="{line}"/><path d="M{R + corner - e} {T}V{pad + corner}A{corner - e} {corner - e} 0 0 0 {R} {pad + e}V{T}Z" fill="{bar}"/>')
    # sides
    group("left", x0, T, pad + corner, mid, (f'<rect x="{x0}" y="{T}" width="{pad}" height="{mid}" fill="url(#{grad}l)"/>' if pad else "") + f'<rect x="{x0 + pad}" y="{T}" width="{e}" height="{mid}" fill="{line}"/>')
    group("right", R, T, pad + corner, mid, (f'<rect x="{R + corner}" y="{T}" width="{pad}" height="{mid}" fill="url(#{grad}r)"/>' if pad else "") + f'<rect x="{R + corner - e}" y="{T}" width="{e}" height="{mid}" fill="{line}"/>')
    group("center", L, T, mid, mid, "")
    # bottom: square corners, so app contents are never cut
    b = e + pad
    group("bottomleft", x0, B, pad + corner, b, (f'<rect x="{x0}" y="{B}" width="{pad}" height="{e}" fill="url(#{grad}l)"/><path d="M{x0 + pad} {B + e}H{x0}A{pad} {pad} 0 0 0 {x0 + pad} {B + b}Z" fill="url(#{grad}q)"/><rect x="{x0 + pad}" y="{B + e}" width="{corner}" height="{pad}" fill="url(#{grad}b)"/>' if pad else "") + f'<rect x="{x0 + pad}" y="{B}" width="{corner}" height="{e}" fill="{line}"/>')
    group("bottom", L, B, mid, b, (f'<rect x="{L}" y="{B + e}" width="{mid}" height="{pad}" fill="url(#{grad}b)"/>' if pad else "") + f'<rect x="{L}" y="{B}" width="{mid}" height="{e}" fill="{line}"/>')
    group("bottomright", R, B, pad + corner, b, (f'<rect x="{R + corner}" y="{B}" width="{pad}" height="{e}" fill="url(#{grad}r)"/><path d="M{R + corner} {B + e}H{R + corner + pad}A{pad} {pad} 0 0 1 {R + corner} {B + b}Z" fill="url(#{grad}w)"/><rect x="{R}" y="{B + e}" width="{corner}" height="{pad}" fill="url(#{grad}b)"/>' if pad else "") + f'<rect x="{R}" y="{B}" width="{corner}" height="{e}" fill="{line}"/>')
    return "".join(s)


active = frame("", "#eef2f1", "#c3cecb", .42, 0)
inactive = frame("inactive-", "#f6f8f8", "#d3dbd9", .24, 200)
# Filling the screen: just the bar, no border or shadow
full = "".join(f'<rect id="decoration-maximized-{n}center" x="{400 + i * 60}" y="0" width="40" height="{TITLE}" fill="{c}"/>' for i, (n, c) in enumerate((("", "#eef2f1"), ("inactive-", "#f6f8f8"))))
(bars / "decoration.svg").write_text(f'<svg xmlns="http://www.w3.org/2000/svg" width="560" height="160" viewBox="0 0 560 160">{active}{inactive}{full}</svg>')

GLYPH = {"minimize": "M17.500 16H28.500", "maximize": "M18 11.500H28V21.500H18Z", "restore": "M17.500 13.500H26V22H17.500ZM20 13.500V11H28.500V19.500H26", "close": "M18 11.500L28 21.500M28 11.500L18 21.500"}
for name, d in GLYPH.items():
    parts = ""
    for i, (state, back, ink) in enumerate((("active", "none", "#16211f"), ("hover", "#e0251b" if name == "close" else "#dbe4e2", "#ffffff" if name == "close" else "#16211f"),
                                            ("pressed", "#b81c14" if name == "close" else "#c9d6d3", "#ffffff" if name == "close" else "#16211f"), ("inactive", "none", "#7d8a87"), ("deactivated", "none", "#b4bfbc"))):
        fill = 'fill="#000" fill-opacity="0"' if back == "none" else f'fill="{back}"'
        parts += f'<g id="{state}-center" transform="translate({i * 60} 0)"><rect width="46" height="32" {fill}/><path d="{d}" fill="none" stroke="{ink}" stroke-width="1"/></g>'
    (bars / f"{name}.svg").write_text(f'<svg xmlns="http://www.w3.org/2000/svg" width="300" height="32" viewBox="0 0 300 32">{parts}</svg>')
(bars / "metadata.desktop").write_text("[Desktop Entry]\nName=Free Range\nComment=Slim title bars\nX-KDE-PluginInfo-Author=Free Range OS project\nX-KDE-PluginInfo-Name=FreeRange\nX-KDE-PluginInfo-Version=1.0\nX-KDE-PluginInfo-License=GPL\nX-KDE-PluginInfo-EnabledByDefault=true\n")
(bars / "FreeRangerc").write_text(f"""[General]
ActiveTextColor=22,33,31,255
InactiveTextColor=112,125,122,255
TitleAlignment=Left
TitleVerticalAlignment=Center
Animation=80
UseTextShadow=false
HaloActive=false
HaloInactive=false
LeftButtons=M
RightButtons=IAX
Shadow=true
DecorationPosition=0

[Layout]
BorderLeft=1
BorderRight=1
BorderBottom=1
TitleEdgeTop=0
TitleEdgeBottom=0
TitleEdgeLeft=9
TitleEdgeRight=1
TitleEdgeTopMaximized=0
TitleEdgeBottomMaximized=0
TitleEdgeLeftMaximized=9
TitleEdgeRightMaximized=0
TitleBorderLeft=8
TitleBorderRight=8
TitleHeight={TITLE}
ButtonWidth=46
ButtonWidthMenu=18
ButtonHeight={TITLE}
ButtonSpacing=0
ButtonMarginTop=0
ExplicitButtonSpacer=10
PaddingTop={PAD}
PaddingBottom={PAD}
PaddingLeft={PAD}
PaddingRight={PAD}
""")

# ------------------------------------------------------------ startup logo
boot = out / "plymouth/themes/freerange"
boot.mkdir(parents=True, exist_ok=True)
Z, SIZE, DOTS = 4, 44, 8
for f in range(30):
    im = Image.new("RGBA", (SIZE * Z, SIZE * Z))
    d = ImageDraw.Draw(im)
    for i in range(DOTS):
        a = 2 * math.pi * (f / 30 - i / DOTS / 1.35)
        r = (2.5 - i * .16) * Z
        x, y = SIZE * Z / 2 + 16 * Z * math.sin(a), SIZE * Z / 2 - 16 * Z * math.cos(a)
        d.ellipse((x - r, y - r, x + r, y + r), fill=(255, 255, 255, round(255 * (1 - i / DOTS))))
    im = im.resize((SIZE, SIZE), Image.LANCZOS)
    im.save(boot / f"throbber-{f + 1:04d}.png")
    im.save(boot / f"animation-{f + 1:04d}.png")
# The drive-password question needs these three, and without them the whole
# startup screen falls back to plain text
def small(name, w, h, paint):
    im = Image.new("RGBA", (w * 4, h * 4))
    paint(ImageDraw.Draw(im))
    im.resize((w, h), Image.LANCZOS).save(boot / name)


small("entry.png", 300, 38, lambda d: d.rounded_rectangle((2, 2, 1197, 149), 22, fill=(24, 40, 44, 255), outline=(120, 140, 142, 255), width=4))
small("bullet.png", 10, 10, lambda d: d.ellipse((6, 6, 33, 33), fill=(255, 255, 255, 255)))
small("lock.png", 28, 32, lambda d: (d.arc((28, 8, 84, 84), 180, 360, fill=(255, 255, 255, 230), width=10),
                                     d.rounded_rectangle((12, 50, 100, 120), 12, fill=(255, 255, 255, 230))))
(boot / "freerange.plymouth").write_text("""[Plymouth Theme]
Name=Free Range
Description=Logo and a quiet spinner
ModuleName=two-step

[two-step]
Font=Inter 12
TitleFont=Inter Light 24
ImageDir=/usr/share/plymouth/themes/freerange
DialogHorizontalAlignment=.5
DialogVerticalAlignment=.62
TitleHorizontalAlignment=.5
TitleVerticalAlignment=.62
HorizontalAlignment=.5
VerticalAlignment=.76
WatermarkHorizontalAlignment=.5
WatermarkVerticalAlignment=.44
Transition=none
TransitionDuration=0.0
BackgroundStartColor=0x000000
BackgroundEndColor=0x000000
ProgressBarBackgroundColor=0x2a3a3d
ProgressBarForegroundColor=0x7ff0d2
MessageBelowAnimation=true

[boot-up]
UseEndAnimation=false

[shutdown]
UseEndAnimation=false

[reboot]
UseEndAnimation=false

[updates]
SuppressMessages=true
ProgressBarShowPercentComplete=true
UseProgressBar=true
Title=Installing updates
SubTitle=Don't turn off your PC

[system-upgrade]
SuppressMessages=true
ProgressBarShowPercentComplete=true
UseProgressBar=true
Title=Updating Free Range OS
SubTitle=Don't turn off your PC
""")
