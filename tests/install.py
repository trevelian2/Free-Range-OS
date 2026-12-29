#!/usr/bin/env python3
"""Installs from the disc on a virtual PC, using only the keyboard, and takes pictures.

    install.py DISC.iso OUTPUT-FOLDER uefi|bios
"""
import json
import os
import shutil
import socket
import subprocess
import sys
import time
from pathlib import Path

ISO, OUT, KIND = sys.argv[1], Path(sys.argv[2]), sys.argv[3]
OUT.mkdir(parents=True, exist_ok=True)
DISK, SOCK = f"/var/tmp/{KIND}.qcow2", f"/tmp/{KIND}.sock"
subprocess.run(["qemu-img", "create", "-q", "-f", "qcow2", DISK, "64G"], check=True)
cmd = ["qemu-system-x86_64", "-machine", "q35,accel=kvm", "-cpu", "host", "-smp", "4", "-m", "6G", "-display", "none", "-no-shutdown",
       "-device", "VGA,xres=1280,yres=800,edid=on", "-device", "virtio-net-pci,netdev=n", "-netdev", "user,id=n",
       "-device", "ich9-ahci,id=a", "-drive", f"file={DISK},if=none,id=d,cache=unsafe", "-device", "ide-hd,drive=d,bus=a.0,bootindex=0",
       "-drive", f"file={ISO},if=none,id=c,media=cdrom,readonly=on", "-device", "ide-cd,drive=c,bus=a.1,bootindex=1",
       "-qmp", f"unix:{SOCK},server=on,wait=off", "-serial", f"file:{OUT}/{KIND}-serial.txt"]
# Send the system's own log out of the virtual PC, without changing the disc
import base64
UNITS = {"systemd.extra-unit.testlog.service": "[Unit]\nDefaultDependencies=no\nAfter=systemd-journald.service\n[Service]\nExecStart=/bin/sh -c 'exec journalctl -f -n all -o short-monotonic | grep --line-buffered -v audit > /dev/ttyS0'\n",
         "systemd.extra-unit.testlog2.service": "[Service]\nExecStart=/bin/sh -c 'exec tail -F /run/freerange-install.log > /dev/ttyS0'\n",
         "systemd.unit-dropin.sysinit.target": "[Unit]\nWants=testlog.service\n",
         "systemd.unit-dropin.graphical.target": "[Unit]\nWants=testlog2.service\n"}
for name, text in UNITS.items():
    cmd += ["-smbios", f"type=11,value=io.systemd.credential.binary:{name}={base64.b64encode(text.encode()).decode()}"]
if KIND == "uefi":
    code = next(p for p in ("/usr/share/OVMF/OVMF_CODE_4M.fd", "/usr/share/OVMF/OVMF_CODE.fd") if os.path.exists(p))
    shutil.copy(code.replace("CODE", "VARS"), "/tmp/vars.fd")
    cmd += ["-drive", f"if=pflash,format=raw,readonly=on,file={code}", "-drive", "if=pflash,format=raw,file=/tmp/vars.fd"]
vm = subprocess.Popen(cmd)
time.sleep(2)
s = socket.socket(socket.AF_UNIX)
s.connect(SOCK)
f = s.makefile("rw")
events, began, shots = [], time.time(), 0


def do(name, **args):
    f.write(json.dumps({"execute": name, "arguments": args}) + "\n")
    f.flush()
    while True:
        m = json.loads(f.readline())
        if "event" in m:
            events.append(m["event"])
        elif "return" in m or "error" in m:
            return m


json.loads(f.readline())
do("qmp_capabilities")


def picture(name):
    path = OUT / f"{KIND}-{name}.png"
    r = do("screendump", filename=str(path), format="png")
    if "error" in r:
        print(r)
    return path


def look():
    from PIL import Image
    p = picture("now")
    for _ in range(20):
        try:
            return Image.open(p).convert("RGB").copy()
        except Exception:
            time.sleep(.1)


def key(*names):
    do("send-key", keys=[{"type": "qcode", "data": n} for n in names])
    time.sleep(.12)


def words(text):
    for c in text:
        key(*(("shift", c.lower()) if c.isupper() else ("spc",) if c == " " else (c,)))


def film(prefix, seconds, stop=None, every=.4):
    """Keep every picture that differs from the one before it."""
    from PIL import ImageChops
    last, end, n = None, time.time() + seconds, 0
    while time.time() < end:
        im = look()
        small = im.resize((160, 100))
        if last is None or ImageChops.difference(small, last).resize((16, 10)).tobytes().count(0) < 440:
            n += 1
            if n < 60:
                im.resize((im.width // 2, im.height // 2)).save(OUT / f"{KIND}-{prefix}-{n:02d}-{time.time() - began:05.0f}s.png")
            last = small
        if stop and stop(im):
            return True
        time.sleep(every)
    return False


def give_up(why):
    print("STOPPED:", why, events)
    picture("stopped")
    vm.kill()
    sys.exit(1)


white = lambda im: im.size[0] >= 1000 and im.getpixel((int(im.width * .75), int(im.height * .5))) == (255, 255, 255)
if not film("a-disc", 240, white):
    give_up("setup never appeared")
time.sleep(4)
picture("b1-welcome"); key("ret"); time.sleep(1.5)
picture("b2-drive"); key("ret"); time.sleep(1.5)
words("Ryan Test"); key("tab"); words("sesame"); key("tab"); words("sesame"); time.sleep(.5)
picture("b3-you"); key("ret"); time.sleep(1.5)
key("spc"); time.sleep(.5)
picture("b4-ready"); key("ret")
events.clear()
start, n = time.time(), 0
while "RESET" not in events and "SHUTDOWN" not in events:
    time.sleep(10)
    n += 1
    picture(f"c-install-{n:02d}")
    key("ret")                              # does nothing until it's done, then restarts
    if time.time() - start > 1500:
        give_up("install took too long")
print(f"install took {time.time() - start:.0f}s")
began = time.time()
signin = lambda im: im.size[0] >= 1000 and sum(im.getpixel((im.width // 2, 60))) > 60
if not film("d-startup", 300, signin):
    give_up("sign-in never appeared")
print(f"sign-in after {time.time() - began:.0f}s")
time.sleep(4)
picture("e-signin")
words("sesame"); picture("e-typed"); key("ret")
film("f-desktop", 45)
picture("g-desktop"); key("meta_l"); time.sleep(4)
picture("g-start"); words("control"); time.sleep(3); picture("g-search"); key("ret"); time.sleep(12)
picture("g-control"); key("alt", "f4"); time.sleep(2)
key("meta_l", "e"); time.sleep(10); picture("g-files")
do("system_powerdown"); time.sleep(8); picture("h-power")
for _ in range(20):
    time.sleep(2)
    if "SHUTDOWN" in events or do("query-status")["return"]["status"] == "shutdown":
        break
time.sleep(3)
vm.kill()
print("done", events[-6:])
