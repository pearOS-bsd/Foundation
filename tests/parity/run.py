#!/usr/bin/env python3
# SPDX-License-Identifier: BSD-2-Clause
"""run.py OUT [--report FILE] [--baseline FILE]

On macOS: build foundation_parity.m against the system Foundation, run every
section with Apple's frameworks and with those of OUT (tools/build.py), and
compare the lines.  Exit status 1 if fewer lines are equal than the baseline
file says (a number), or if our run did not use our Foundation.
"""
import argparse
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))


def run(prog, section, env_extra):
    env = dict(os.environ, PEAR_PARITY="1", TZ="UTC", **env_extra)
    try:
        r = subprocess.run([prog, section], capture_output=True, timeout=60, env=env)
        out, err, rc = r.stdout, r.stderr, r.returncode
    except subprocess.TimeoutExpired as e:
        out, err, rc = e.stdout or b"", e.stderr or b"", "timeout"
    return out.decode("utf-8", "replace"), err.decode("utf-8", "replace"), rc


def table(text):
    lines = {}
    for line in text.split("\n"):
        if ": " in line:
            k, v = line.split(": ", 1)
            # process ids and addresses differ between two runs by nature
            v = re.sub(r"0x[0-9a-f]{6,}", "ADDR", v)
            v = re.sub(r"(pear-fnd-|parity\.)\d+", r"\1PID", v)
            lines[k] = v
    return lines


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("out")
    ap.add_argument("--report")
    ap.add_argument("--baseline")
    a = ap.parse_args()
    out = os.path.abspath(a.out)
    prog = os.path.join(out, "foundation_parity")
    subprocess.check_call(["clang", "-arch", "x86_64", "-fno-objc-arc", "-fobjc-exceptions", "-w", "-framework",
                           "Foundation", os.path.join(HERE, "foundation_parity.m"), "-o", prog])
    # the same for the Swift half
    sprog = os.path.join(out, "swift_parity")
    subprocess.check_call(["xcrun", "swiftc", "-swift-version", "5", "-suppress-warnings", "-target",
                           "x86_64-apple-macosx13.0", os.path.join(HERE, "swift_parity.swift"), "-o", sprog])
    total = equal = 0
    report = []
    ours_env = {"DYLD_FRAMEWORK_PATH": out}
    for prog, s in [(p, s) for p in (prog, sprog) for s in subprocess.check_output([p], text=True).split()]:
        aout, _, arc = run(prog, s, {})
        oout, oerr, orc = run(prog, s, ours_env)
        used = [x for x in oerr.split("\n") if x.startswith("foundation ")]
        if used and out not in used[0]:
            sys.exit("our run did not use our Foundation: " + oerr[:200])
        want, got = table(aout), table(oout)
        ok = sum(1 for k, v in want.items() if got.get(k) == v)
        total += len(want)
        equal += ok
        report.append("== %s: %d of %d (Apple exit %s, ours %s)" % (s, ok, len(want), arc, orc))
        for k, v in want.items():
            if got.get(k) != v:
                report.append("  %s\n    apple: %s\n    ours:  %s" % (k, v[:3000], got.get(k, "<not reached>")[:3000]))
        if orc != 0:
            report.append("  stderr: " + "\n  stderr: ".join(oerr.strip().split("\n")[:12]))
    report.append("equal %d of %d" % (equal, total))
    text = "\n".join(report)
    print(text)
    if a.report:
        with open(a.report, "w") as f:
            f.write(text + "\n")
    if a.baseline:
        with open(a.baseline) as f:
            need = int(f.read())
        if equal < need:
            sys.exit("fewer equal lines than the baseline %d" % need)


if __name__ == "__main__":
    main()
