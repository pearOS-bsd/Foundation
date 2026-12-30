#!/usr/bin/env python3
# SPDX-License-Identifier: BSD-2-Clause
"""List the Objective-C methods a candidate implementation has.

candidates.py objc-source DIR...      methods of @implementation blocks
candidates.py otool FILE              output of llvm-objdump --objc-meta-data
prints "class<TAB>+|-<TAB>selector".
"""
import os
import re
import sys


def strip(text):
    text = re.sub(r"/\*.*?\*/", " ", text, flags=re.S)
    text = re.sub(r"//[^\n]*", " ", text)
    return re.sub(r'"(\\.|[^"\\\n])*"', '""', text)


def selector(decl):
    """"- (id)a:(int)x b:(id)y" -> "a:b:"."""
    d = decl[1:].strip()
    # drop parenthesised types, innermost first
    prev = None
    while prev != d:
        prev = d
        d = re.sub(r"\([^()]*\)", " ", d)
    keys = re.findall(r"([A-Za-z_]\w*)?\s*:", d)
    if keys:
        return "".join(k + ":" for k in keys)
    words = re.findall(r"[A-Za-z_]\w*", d)
    return words[0] if words else ""


def from_source(dirs):
    for top in dirs:
        for root, _, files in os.walk(top):
            if "platform_windows" in root or "platform_solaris" in root or "test" in root.split(os.sep):
                continue
            for f in files:
                if not f.endswith((".m", ".mm")):
                    continue
                cls = None
                decl = None
                with open(os.path.join(root, f), errors="replace") as fh:
                    for line in strip(fh.read()).split("\n"):
                        s = line.strip()
                        m = re.match(r"@implementation\s+(\w+)", s)
                        if m:
                            cls = m.group(1)
                            continue
                        if s.startswith("@end"):
                            cls = None
                            continue
                        if not cls:
                            continue
                        if decl is None and re.match(r"[-+]\s*[\(A-Za-z]", line):
                            decl = s
                        elif decl is not None:
                            decl += " " + s
                        if decl is not None and ("{" in decl or decl.rstrip().endswith(";")):
                            yield cls, decl[0], selector(decl.split("{")[0].rstrip(";"))
                            decl = None


def from_otool(path):
    with open(path, errors="replace") as fh:
        for line in fh:
            m = re.search(r"imp\s+(?:0x[0-9a-f]+\s+)?([-+])\[([^\s\](]+)(?:\([^)]*\))?\s+([^\]]+)\]", line)
            if m:
                yield m.group(2), m.group(1), m.group(3)


if __name__ == "__main__":
    it = from_otool(sys.argv[2]) if sys.argv[1] == "otool" else from_source(sys.argv[2:])
    for row in sorted(set(it)):
        print("\t".join(row))
