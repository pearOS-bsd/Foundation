#!/usr/bin/env python3
# SPDX-License-Identifier: BSD-2-Clause
"""run.py OUT WORK [--report FILE] [--only NAME]

On macOS: run command line tools of the system with Apple's frameworks and again
with the Foundation of OUT (tools/build.py), and compare output and exit status.
The tools are copied to WORK and signed ad hoc there (SIP keeps DYLD_ variables
from the originals); nothing of them goes into the repository.
"""
import argparse
import os
import re
import shutil
import subprocess
import sys

# name, command, arguments ({w} is the fixture folder); the commands only read, or write in {w}
CASES = [
    ("defaults-write", "/usr/bin/defaults", ["write", "org.pearos.fnd.test", "k", "-array", "a", "b c", "é"]),
    ("defaults-read", "/usr/bin/defaults", ["read", "org.pearos.fnd.test"]),
    ("defaults-dict", "/usr/bin/defaults", ["write", "org.pearos.fnd.test", "d", "{x = 1; y = (2, 3); \"z z\" = <0fbd77>;}"]),
    ("defaults-read2", "/usr/bin/defaults", ["read", "org.pearos.fnd.test"]),
    ("defaults-type", "/usr/bin/defaults", ["read-type", "org.pearos.fnd.test", "k"]),
    ("defaults-export", "/usr/bin/defaults", ["export", "org.pearos.fnd.test", "-"]),
    ("defaults-delete", "/usr/bin/defaults", ["delete", "org.pearos.fnd.test"]),
    ("defaults-missing", "/usr/bin/defaults", ["read", "org.pearos.fnd.test"]),
    ("textutil-txt", "/usr/bin/textutil", ["-convert", "txt", "-stdout", "{w}/a.html"]),
    ("textutil-html", "/usr/bin/textutil", ["-convert", "html", "-stdout", "{w}/a.txt"]),
    ("textutil-rtf", "/usr/bin/textutil", ["-convert", "rtf", "-stdout", "{w}/a.txt"]),
    ("textutil-info", "/usr/bin/textutil", ["-info", "{w}/a.html"]),
    ("sips-info", "/usr/bin/sips", ["-g", "all", "{w}/a.png"]),
    ("uttype-info", "/usr/bin/uttype", ["public.png"]),
    ("uttype-ext", "/usr/bin/uttype", ["--extension", "txt"]),
    ("mdls", "/usr/bin/mdls", ["-name", "kMDItemFSName", "{w}/a.txt"]),
    ("mdfind", "/usr/bin/mdfind", ["-onlyin", "{w}", "-name", "a.txt"]),
    ("osascript", "/usr/bin/osascript", ["-e", "set x to {1, 2, 3}", "-e", "return (count x) * 7"]),
    ("osascript-js", "/usr/bin/osascript", ["-l", "JavaScript", "-e", "ObjC.import('Foundation'); $.NSHomeDirectory().js.length > 0"]),
    ("dscl-users", "/usr/bin/dscl", [".", "read", "/Users/root", "NFSHomeDirectory"]),
    ("dscacheutil", "/usr/bin/dscacheutil", ["-q", "group", "-a", "name", "wheel"]),
    ("pkgutil-pkgs", "/usr/sbin/pkgutil", ["--pkg-info", "com.apple.pkg.CLTools_Executables"]),
    ("system_profiler", "/usr/sbin/system_profiler", ["SPSoftwareDataType", "-detailLevel", "mini"]),
    ("networksetup", "/usr/sbin/networksetup", ["-listallhardwareports"]),
    ("softwareupdate", "/usr/sbin/softwareupdate", ["--help"]),
    ("pmset", "/usr/bin/pmset", ["-g", "cap"]),
    ("codesign", "/usr/bin/codesign", ["-d", "--entitlements", "-", "--xml", "/usr/bin/true"]),
    ("security-list", "/usr/bin/security", ["list-keychains"]),
    ("csrutil", "/usr/bin/csrutil", ["status"]),
    ("spctl", "/usr/sbin/spctl", ["--status"]),
    ("iconutil", "/usr/bin/iconutil", ["-c", "iconset", "-o", "{w}/out.iconset", "{w}/missing.icns"]),
    ("tiffutil", "/usr/bin/tiffutil", ["-info", "{w}/a.tiff"]),
    ("afinfo", "/usr/bin/afinfo", ["/System/Library/Sounds/Ping.aiff"]),
    ("hidutil", "/usr/bin/hidutil", ["property", "--get", "UserKeyMapping"]),
    ("automationmodetool", "/usr/bin/automationmodetool", ["help"]),
    ("pl", "/usr/bin/pl", ["-input", "{w}/a.plist"]),
    ("atos", "/usr/bin/atos", ["-o", "/usr/bin/true", "0x100000000"]),
    ("sfltool", "/usr/bin/sfltool", ["help"]),
    ("pluginkit", "/usr/bin/pluginkit", ["-m", "-i", "org.pearos.none"]),
    ("kextstat", "/usr/sbin/kextstat", ["-h"]),
    ("fdesetup", "/usr/bin/fdesetup", ["status"]),
]
PNG = bytes.fromhex("89504e470d0a1a0a0000000d4948445200000002000000020802000000fdd49a73"
                    "0000001649444154789c63f8cfc0f09f01040c10001301000f0e02ff")


def fixtures(w):
    os.makedirs(w, exist_ok=True)
    with open(os.path.join(w, "a.txt"), "w") as f:
        f.write("first line\nsecond: é and <tag> & more\n")
    with open(os.path.join(w, "a.html"), "w") as f:
        f.write("<html><head><meta charset=\"utf-8\"><title>T</title></head><body><h1>Head</h1><p>Some "
                "<b>bold</b> é text</p></body></html>\n")
    with open(os.path.join(w, "a.plist"), "w") as f:
        f.write("{ a = 1; b = (x, \"y z\"); }\n")
    with open(os.path.join(w, "a.png"), "wb") as f:
        f.write(PNG)
    subprocess.run(["sips", "-s", "format", "tiff", os.path.join(w, "a.png"), "--out", os.path.join(w, "a.tiff")],
                   capture_output=True)


def clean(text):
    text = re.sub(r"0x[0-9a-f]{6,}", "ADDR", text)
    text = re.sub(r"\d{4}-\d\d-\d\d \d\d:\d\d:\d\d(\.\d+)?( [+-]\d{4})?", "TIME", text)
    return re.sub(r"\[\d+:[0-9a-f]+\]", "[PID]", text)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("out")
    ap.add_argument("work")
    ap.add_argument("--report")
    ap.add_argument("--only")
    a = ap.parse_args()
    out, work = os.path.abspath(a.out), os.path.abspath(a.work)
    bins, fix = os.path.join(work, "bin"), os.path.join(work, "fix")
    os.makedirs(bins, exist_ok=True)
    fixtures(fix)
    report, same, total = [], 0, 0
    for name, tool, args in CASES:
        if a.only and not name.startswith(a.only):
            continue
        if not os.path.exists(tool):
            report.append("%s: not on this system" % name)
            continue
        copy = os.path.join(bins, os.path.basename(tool))
        if not os.path.exists(copy):
            shutil.copyfile(tool, copy)
            os.chmod(copy, 0o755)
            subprocess.run(["codesign", "-f", "-s", "-", copy], capture_output=True)
        results = []
        for env in ({}, {"DYLD_FRAMEWORK_PATH": out}):
            try:
                r = subprocess.run([copy] + [x.replace("{w}", fix) for x in args], capture_output=True, timeout=30,
                                   env=dict(os.environ, TZ="UTC", **env))
                err = r.stderr.decode("utf-8", "replace")
                results.append((r.returncode, clean(r.stdout.decode("utf-8", "replace")), err))
            except subprocess.TimeoutExpired:
                results.append(("timeout", "", ""))
        (arc, aout, aerr), (orc, oout, oerr) = results
        total += 1
        if arc == orc and aout == oout:
            same += 1
            report.append("%s: same (exit %s, %d bytes)" % (name, arc, len(aout)))
        else:
            report.append("%s: DIFFERENT (Apple exit %s, ours %s)" % (name, arc, orc))
            report.append("  apple out: %r\n  ours out:  %r" % (aout[:400], oout[:400]))
            noise = ("is implemented in both", "setVersion")
            lines = [x for x in oerr.split("\n") if x and not any(n in x for n in noise)]
            report.append("  apple err: %r\n  ours err:  %r" % (aerr[:300], "\n".join(lines[:8])[:900]))
    report.append("same %d of %d" % (same, total))
    text = "\n".join(report)
    print(text)
    if a.report:
        with open(a.report, "w") as f:
            f.write(text + "\n")


if __name__ == "__main__":
    main()
