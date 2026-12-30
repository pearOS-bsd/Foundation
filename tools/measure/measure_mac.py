#!/usr/bin/env python3
# SPDX-License-Identifier: BSD-2-Clause
"""Run on a Mac: what do programs and frameworks import and call from Foundation?

measure_mac.py OUTDIR (with ./selrefs built from selrefs.m beside this file)

Writes programs.txt / frameworks.txt (image paths), imports.tsv
(image, symbol) and selectors.tsv (image, selector).  Programs are the
executables of the system applications and the CoreServices agents pearOS
uses; frameworks are their recursive load-command closure.
"""
import os
import struct
import subprocess
import sys

CS = "/System/Library/CoreServices/"
APP_DIRS = ["/System/Applications", "/System/Applications/Utilities"]
CS_APPS = ["Finder", "Dock", "SystemUIServer", "ControlCenter", "NotificationCenter",
           "Spotlight", "loginwindow", "WindowManager"]
MAGIC64 = 0xfeedfacf


def thin_offset(data):
    """Offset of the x86_64 slice, or None if this is no 64 bit Mach-O."""
    if len(data) < 32:
        return None
    if struct.unpack_from("<I", data)[0] == MAGIC64:
        return 0
    if struct.unpack_from(">I", data)[0] == 0xcafebabe:
        for i in range(struct.unpack_from(">I", data, 4)[0] & 0xff):
            cpu, _, off, _, _ = struct.unpack_from(">IIIII", data, 8 + 20 * i)
            if cpu == 0x01000007:
                return off
    return None


def program_files():
    apps = []
    for d in APP_DIRS:
        apps += [os.path.join(d, a) for a in sorted(os.listdir(d)) if a.endswith(".app")]
    apps += [CS + a + ".app" for a in CS_APPS]
    out = []
    for app in apps:
        for root, _, files in os.walk(app):
            for f in files:
                p = os.path.join(root, f)
                if os.path.islink(p) or not os.path.isfile(p):
                    continue
                try:
                    with open(p, "rb") as fh:
                        head = fh.read(4096)
                except OSError:
                    continue
                if thin_offset(head) is not None:
                    out.append(p)
    return out


def exe_selectors(path):
    """Selector names of an on-disk file: the targets of __objc_selrefs."""
    with open(path, "rb") as fh:
        data = fh.read()
    base = thin_offset(data)
    if base is None:
        return []
    ncmds = struct.unpack_from("<I", data, base + 16)[0]
    off = base + 32
    text_vm = 0
    sects = []
    for _ in range(ncmds):
        cmd, size = struct.unpack_from("<II", data, off)
        if cmd == 0x19:
            name = data[off + 8:off + 24].rstrip(b"\0")
            vmaddr = struct.unpack_from("<Q", data, off + 24)[0]
            if name == b"__TEXT":
                text_vm = vmaddr
            for i in range(struct.unpack_from("<I", data, off + 64)[0]):
                s = off + 72 + 80 * i
                if data[s:s + 16].rstrip(b"\0") == b"__objc_selrefs":
                    addr, sz, foff = struct.unpack_from("<QQI", data, s + 32)
                    sects.append((foff, sz))
        off += size
    out = []
    for foff, sz in sects:
        for i in range(sz // 8):
            v = struct.unpack_from("<Q", data, base + foff + 8 * i)[0]
            # chained fixup rebase (target in the low 36 bits) or a plain address
            target = v & 0xfffffffff
            rel = target - text_vm if target >= text_vm else target
            end = data.find(b"\0", base + rel)
            out.append(data[base + rel:end].decode("utf-8", "replace"))
    return out


def dyld_info(flag, path):
    r = subprocess.run(["dyld_info", "-arch", "x86_64", flag, path], capture_output=True, text=True)
    return r.stdout.splitlines()


def dependents(path):
    out = []
    for line in dyld_info("-dependents", path):
        line = line.strip()
        if "/" in line and not line.endswith(":") and not line.endswith("]:"):
            out.append(line[line.index("/"):] if not line.startswith("@") else line)
    return out


def main():
    outdir = sys.argv[1]
    os.makedirs(outdir, exist_ok=True)
    progs = program_files()
    seen = set()
    todo = []
    for p in progs:
        todo += dependents(p)
    frameworks = []
    while todo:
        d = todo.pop()
        if d in seen or not (d.startswith("/System/") or d.startswith("/usr/lib/")):
            continue
        seen.add(d)
        deps = dependents(d)
        if not deps:
            continue
        todo += deps
        # Foundation itself, its Swift overlays and CoreFoundation are not consumers
        leaf = os.path.basename(d)
        if leaf in ("Foundation", "CoreFoundation") or leaf.startswith("libswift"):
            continue
        frameworks.append(d)
    frameworks.sort()
    with open(os.path.join(outdir, "programs.txt"), "w") as f:
        f.write("\n".join(progs) + "\n")
    with open(os.path.join(outdir, "frameworks.txt"), "w") as f:
        f.write("\n".join(frameworks) + "\n")
    with open(os.path.join(outdir, "imports.tsv"), "w") as f:
        for p in progs + frameworks:
            for line in dyld_info("-imports", p):
                parts = line.split()
                if "(from Foundation)" in line.replace("[weak-import] ", ""):
                    sym = [w for w in parts if w.startswith("_")]
                    if sym:
                        f.write("%s\t%s\n" % (p, sym[0]))
    with open(os.path.join(outdir, "selectors.tsv"), "w") as f:
        for p in progs:
            for s in exe_selectors(p):
                f.write("%s\t%s\n" % (p, s))
        f.flush()
        here = os.path.dirname(os.path.abspath(__file__))
        # one process per image: a framework that fails to load must not take the rest with it
        for p in frameworks:
            subprocess.run([os.path.join(here, "selrefs"), p], stdout=f, stderr=subprocess.DEVNULL)


if __name__ == "__main__":
    main()
