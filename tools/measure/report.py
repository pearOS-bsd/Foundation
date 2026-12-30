#!/usr/bin/env python3
# SPDX-License-Identifier: BSD-2-Clause
"""Rank what programs and frameworks use from Foundation and compare candidates.

report.py MEASUREDIR OUTDIR name=cand.tsv[+cand2.tsv] ...

MEASUREDIR holds the output of measure_mac.py and classdump.tsv.  Writes
classes.tsv, methods.tsv, symbols.tsv and summary.txt.  Static measure: a
selector an image references counts for every Foundation class that has a
method of that name, so method weights are an upper bound per class.
"""
import collections
import os
import sys


def rows(path):
    with open(path, errors="replace") as f:
        for line in f:
            yield line.rstrip("\n").split("\t")


def main():
    src, out = sys.argv[1], sys.argv[2]
    os.makedirs(out, exist_ok=True)
    programs = set(open(os.path.join(src, "programs.txt")).read().split("\n")) - {""}

    classes = collections.defaultdict(lambda: (set(), set()))
    symbols = collections.defaultdict(lambda: (set(), set()))
    for img, sym in rows(os.path.join(src, "imports.tsv")):
        side = 0 if img in programs else 1
        for prefix in ("_OBJC_CLASS_$_", "_OBJC_METACLASS_$_", "_OBJC_EHTYPE_$_"):
            if sym.startswith(prefix):
                classes[sym[len(prefix):]][side].add(img)
                break
        else:
            symbols[sym][side].add(img)

    sels = collections.defaultdict(lambda: (set(), set()))
    for r in rows(os.path.join(src, "selectors.tsv")):
        if len(r) == 2:
            sels[r[1]][0 if r[0] in programs else 1].add(r[0])

    methods = {}  # (class, kind, sel) -> image of the class
    superclass = {}
    for cls, img, sup, kind, sel in rows(os.path.join(src, "classdump.tsv")):
        superclass[cls] = sup
        if kind != ".":
            methods[(cls, kind, sel)] = img

    cands = []
    for spec in sys.argv[3:]:
        name, files = spec.split("=", 1)
        have = set()
        names = set()
        for f in files.split("+"):
            for r in rows(f):
                if len(r) == 3:
                    have.add((r[0], r[1], r[2]))
                    names.add(r[0])
        cands.append((name, have, names))

    def has(have, cls, kind, sel):
        """In the class itself or in a superclass (Apple's hierarchy)."""
        while cls and cls not in ("-", "NSObject"):
            if (cls, kind, sel) in have:
                return True
            cls = superclass.get(cls)
        return False

    public = lambda c: c.startswith("NS")
    used_classes = sorted((c for c in classes if public(c) and c in superclass),
                          key=lambda c: (-len(classes[c][0]), -len(classes[c][1]), c))
    needed = []
    for (cls, kind, sel) in methods:
        if cls not in classes or not public(cls) or sel.startswith("_") or sel.startswith("."):
            continue
        p, f = sels.get(sel, ((), ()))
        if p or f:
            needed.append((len(p), len(f), cls, kind, sel))
    needed.sort(key=lambda r: (-r[0], -r[1], r[2], r[3], r[4]))

    names = [c[0] for c in cands]
    with open(os.path.join(out, "classes.tsv"), "w") as fh:
        fh.write("class\timage\tprograms\tframeworks\tused_methods\t%s\n" % "\t".join(names))
        per = collections.defaultdict(list)
        for r in needed:
            per[r[2]].append(r)
        img_of = {}
        for (cls, _, _), img in methods.items():
            img_of[cls] = img
        for c in used_classes:
            cols = []
            for name, have, have_names in cands:
                cols.append(str(sum(1 for r in per[c] if has(have, c, r[3], r[4]))))
            fh.write("%s\t%s\t%d\t%d\t%d\t%s\n" % (c, img_of.get(c, "Foundation"), len(classes[c][0]),
                                                    len(classes[c][1]), len(per[c]), "\t".join(cols)))
    with open(os.path.join(out, "methods.tsv"), "w") as fh:
        fh.write("programs\tframeworks\tclass\tkind\tselector\t%s\n" % "\t".join(names))
        for p, f, cls, kind, sel in needed:
            fh.write("%d\t%d\t%s\t%s\t%s\t%s\n" % (p, f, cls, kind, sel, "\t".join(
                "1" if has(h, cls, kind, sel) else "0" for _, h, _ in cands)))
    with open(os.path.join(out, "symbols.tsv"), "w") as fh:
        fh.write("symbol\tprograms\tframeworks\n")
        for s in sorted(symbols, key=lambda s: (-len(symbols[s][0]), -len(symbols[s][1]), s)):
            fh.write("%s\t%d\t%d\n" % (s, len(symbols[s][0]), len(symbols[s][1])))

    weight = sum(r[0] for r in needed)
    nf = len(programs)
    with open(os.path.join(out, "summary.txt"), "w") as fh:
        fh.write("programs %d, frameworks %d\n" % (nf, len(open(os.path.join(src, "frameworks.txt")).read().split())))
        fh.write("classes imported from Foundation: %d (by programs %d)\n"
                 % (len(used_classes), sum(1 for c in used_classes if classes[c][0])))
        fh.write("methods of those classes whose selector is referenced: %d (by programs %d)\n"
                 % (len(needed), sum(1 for r in needed if r[0])))
        fh.write("other imported symbols: %d (by programs %d)\n" % (len(symbols), sum(1 for s in symbols if symbols[s][0])))
        fh.write("candidate\tclasses\tmethods\tmethods_of_programs\tweighted_by_programs\n")
        for name, have, have_names in cands:
            nc = sum(1 for c in used_classes if c in have_names)
            m = [r for r in needed if has(have, r[2], r[3], r[4])]
            mp = [r for r in m if r[0]]
            fh.write("%s\t%d\t%d\t%d\t%.1f%%\n" % (name, nc, len(m), len(mp), 100.0 * sum(r[0] for r in m) / weight))


if __name__ == "__main__":
    main()
