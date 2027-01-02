#!/usr/bin/env python3
# SPDX-License-Identifier: BSD-2-Clause
"""Build Foundation.framework from upstream/darling-foundation and ours/port against our CoreFoundation.

build.py OUT --cf PATH/CoreFoundation [--deps DIR] [-j N] [--keep-going]

DIR (default: beside this repository) holds checkouts of CoreFoundation,
libobjc and libsystem (private headers only).  Runs on macOS with Apple's
clang; OUT/Foundation.framework can be used with DYLD_FRAMEWORK_PATH=OUT
together with OUT/CoreFoundation.framework (a copy of --cf).

Not for the image.
"""
import argparse
import concurrent.futures
import os
import re
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DARLING = os.path.join(HERE, "upstream", "darling-foundation")
CFHEADERS = os.path.join(HERE, "upstream", "darling-corefoundation-headers")
PORT = os.path.join(HERE, "ours", "port")
# the Swift half of Foundation (bridging, the value types): macOS keeps it in the same binary
OVERLAY = os.path.join(HERE, "upstream", "swift-foundation-overlay")
# constants that upstream defines both in NSError.m (CoreFoundation there) and in NSErrorConstants.m
ERROR_CONSTANTS = """NSCocoaErrorDomain NSRecoveryAttempterErrorKey NSHelpAnchorErrorKey NSLocalizedDescriptionKey NSPOSIXErrorDomain NSMachErrorDomain NSLocalizedRecoverySuggestionErrorKey NSLocalizedFailureReasonErrorKey NSOSStatusErrorDomain NSLocalizedRecoveryOptionsErrorKey""".split()
FILE_FLAGS = {
    # our CoreFoundation has the classes of its own objects
    "NSError.m": ["-D%s=%s_NSError" % (n, n) for n in ERROR_CONSTANTS] + ["-D__NSCFError=__PearUnused_NSCFError"],
    "NSCharacterSet.m": ["-D__NSCFCharacterSet=__PearUnused_NSCFCharacterSet"],
    # NSLog.m and NSDebug.m both define it (upstream's linker keeps one)
    "NSDebug.m": ["-D_NSPrintForDebugger=_NSPrintForDebugger_NSDebug"],
    "NSUnkeyedPortCoder.m": ["-include", "mach/vm_param.h"],
    "NSXPCConnection.m": ["-include", "pear_xpc.h"],
    # NSMachPort of our CoreFoundation has Apple's ivar name for the word upstream calls _reserved
    "NSPort.m": ["-D_reserved=_retainCount"],
    "NSAttributedString.m": ["-include", "pear_attributedstring.h"],
    "NSPropertyListSerialization.m": ["-DPEAR_FRAMEWORK_DECLARATIONS"],
}


def lines(path):
    if not os.path.exists(path):
        return []
    with open(path) as f:
        return [x for x in (line.split("#")[0].strip() for line in f) if x]


def darling_sources():
    with open(os.path.join(DARLING, "CMakeLists.txt")) as f:
        block = f.read().split("set(foundation_sources", 1)[1].split("\n)", 1)[0]
    out = []
    for name in (line.split("#")[0].strip() for line in block.split("\n")):
        if name and name not in out:
            out.append(name)
    return out


def private_headers(out, deps, sdk):
    """Headers that the SDK does not have, gathered in OUT/private."""
    priv = os.path.join(out, "private")
    shutil.rmtree(priv, ignore_errors=True)
    for d in ("CoreFoundation", "unicode", "objc", "xpc"):
        os.makedirs(os.path.join(priv, d))
    public = set(os.listdir(os.path.join(sdk, "System/Library/Frameworks/CoreFoundation.framework/Headers")))
    for name in os.listdir(CFHEADERS):
        if name.endswith(".h") and name not in public:
            shutil.copy(os.path.join(CFHEADERS, name), os.path.join(priv, "CoreFoundation", name))
    icu = os.path.join(deps, "CoreFoundation", "upstream", "swift-foundation-icu", "include")
    for name in os.listdir(os.path.join(icu, "_foundation_unicode")):
        with open(os.path.join(priv, "unicode", name), "w") as f:
            f.write("#include <_foundation_unicode/%s>\n" % name)
    shutil.copy(os.path.join(deps, "libobjc", "upstream", "objc4", "runtime", "objc-internal.h"),
                os.path.join(priv, "objc"))
    shutil.copy(os.path.join(deps, "libsystem", "src", "libsystem", "include", "bootstrap_priv.h"), priv)
    shutil.copy(os.path.join(deps, "libsystem", "src", "libclosure", "Block_private.h"), priv)
    shutil.copy(os.path.join(deps, "libsystem", "src", "libsystem", "include", "xpc", "private.h"),
                os.path.join(priv, "xpc"))
    # darling-foundation includes CoreFoundation's private headers with and without the framework prefix
    return [priv, os.path.join(priv, "CoreFoundation"), icu]


# the parts of the overlay that conform Foundation's types to Combine's protocols
COMBINE = ("CombineTypealiases.swift", "Publishers+", "Schedulers+")


# the Swift half is built for the system it reports: AttributedString and the rope use that standard library
SWIFT_TARGET = "x86_64-apple-macosx26.0"
COLLECTIONS = os.path.join(HERE, "upstream", "swift-collections")
FOUNDATION_SWIFT = os.path.join(HERE, "upstream", "swift-foundation")


def swift_sources(folder):
    return sorted(os.path.join(d, f) for d, _, files in os.walk(folder) for f in files if f.endswith(".swift"))


def rope_module(out, sdk, incremental):
    """swift-collections' rope and big string (the storage of AttributedString) as a module of their own, linked
    into the framework.  Its two folders are one module here, so the import between them is dropped."""
    obj = os.path.join(out, "obj", "rope.swift.o")
    folder = os.path.join(out, "rope")
    module = os.path.join(folder, "_RopeModule.swiftmodule")
    sources = swift_sources(COLLECTIONS)
    if incremental and os.path.exists(obj) and os.path.exists(module) and os.path.getmtime(obj) > max(map(os.path.getmtime, sources)):
        return obj, folder
    os.makedirs(folder, exist_ok=True)
    copies = []
    for n, source in enumerate(sources):
        copy = os.path.join(folder, "%d-%s" % (n, os.path.basename(source)))
        with open(source) as f, open(copy, "w") as g:
            g.write(re.sub(r"(?m)^\s*import InternalCollectionsUtilities\b.*$", "", f.read()))
        copies.append(copy)
    r = subprocess.run(["xcrun", "swiftc", "-target", SWIFT_TARGET, "-sdk", sdk, "-O", "-wmo",
                        "-enable-library-evolution", "-parse-as-library", "-swift-version", "5", "-suppress-warnings",
                        "-module-name", "_RopeModule", "-module-cache-path", os.path.join(out, "modules"),
                        "-emit-module", "-emit-module-path", module, "-emit-object", "-o", obj] + copies,
                       capture_output=True, text=True)
    if r.returncode:
        sys.exit("swift-collections does not compile:\n" + "\n".join(
            x for x in r.stderr.split("\n") if ": error:" in x)[:4000])
    return obj, folder


def system_overlay(out, sdk):
    """FilePath.init(URL): the _System_Foundation module that macOS's Foundation contains."""
    obj = os.path.join(out, "obj", "system-foundation.swift.o")
    subprocess.check_call(["xcrun", "swiftc", "-target", SWIFT_TARGET, "-sdk", sdk, "-O", "-wmo",
                           "-enable-library-evolution", "-parse-as-library", "-swift-version", "5", "-suppress-warnings",
                           "-module-name", "_System_Foundation", "-module-cache-path", os.path.join(out, "modules"),
                           "-Xfrontend", "-disable-autolink-framework", "-Xfrontend", "Foundation",
                           "-c", "-o", obj, os.path.join(PORT, "system", "FilePath.swift")])
    return obj


def swift_overlay(out, sdk, incremental, combine, deps):
    """Objects of the Swift overlay and the flags that link them."""
    obj = os.path.join(out, "obj", "overlay-combine.swift.o" if combine else "overlay.swift.o")
    sources = sorted(os.path.join(OVERLAY, f) for f in os.listdir(OVERLAY)
                     if f.endswith(".swift") and (combine or not f.startswith(COMBINE)))
    # Foundation newer than 5.3: declarations of swift-foundation and pearOS's own
    for extra in (FOUNDATION_SWIFT, os.path.join(PORT, "swift")):
        # swift-foundation's stand-in for Measurement.FormatStyle: ours/port/swift has the whole style
        sources += [f for f in swift_sources(extra) if not f.endswith("Measurement+FormatStyle+Stub.swift")]
    rope, ropedir = rope_module(out, sdk, incremental)
    shims = os.path.join(OVERLAY, "shims")
    target = ["-arch", "x86_64", "-mmacosx-version-min=13.0"]
    if not (incremental and os.path.exists(obj) and os.path.getmtime(obj) > max(map(os.path.getmtime, sources))):
        cmd = ["xcrun", "swiftc", "-target", SWIFT_TARGET, "-sdk", sdk, "-O", "-wmo",
               "-enable-library-evolution", "-parse-as-library", "-swift-version", "5", "-suppress-warnings",
               "-module-name", "Foundation", "-package-name", "Foundation", "-module-link-name", "swiftFoundation", "-autolink-force-load",
               "-module-cache-path", os.path.join(out, "modules"), "-I", shims, "-I", ropedir, "-c", "-o", obj]
        # the format styles call ICU's C functions through swift-foundation-icu's module map (unrenamed symbols: libicucore)
        icu = os.path.join(deps, "CoreFoundation", "upstream", "swift-foundation-icu", "include")
        cmd += ["-I", os.path.join(icu, "_foundation_unicode"), "-Xcc", "-I" + icu]
        cmd += ["-D", "PEAR_COMBINE"] if combine else []
        r = subprocess.run(cmd + sources, capture_output=True, text=True)
        with open(os.path.join(out, "log", "overlay.swift.log"), "w") as f:
            f.write(r.stderr)
        if r.returncode:
            sys.exit("the Swift overlay does not compile:\n" + "\n".join(
                x for x in r.stderr.split("\n") if ": error:" in x)[:4000])
    objs = [obj, rope, system_overlay(out, sdk)]
    for name in ("DataThunks.m", "BundleLookup.mm"):
        o = os.path.join(out, "obj", name + ".o")
        subprocess.check_call(["clang", "-c"] + target + ["-fno-objc-arc", "-fblocks", "-w", "-I", shims, os.path.join(OVERLAY, name),
                                                          "-o", o])
        objs.append(o)
    swiftlib = os.path.join(sdk, "usr", "lib", "swift")
    return objs, ["-L" + swiftlib] + (["-Wl,-weak_framework,Combine"] if combine else [])


# symbols macOS's Foundation re-exports from another library (ours/port/reexport/NAME.txt): the same here
REEXPORT = {
    "CoreAutoLayout": "/System/Library/PrivateFrameworks/CoreAutoLayout.framework/Versions/A/CoreAutoLayout",
    "CFNetwork": "/System/Library/Frameworks/CFNetwork.framework/Versions/A/CFNetwork",
    "CoreServices": "/System/Library/Frameworks/CoreServices.framework/Versions/A/CoreServices",
}


def reexports(out, only):
    """Weakly linked text stubs of those libraries and the list of the symbols to pass on.  only: NAME -> the library of that name to be used
    (pearOS' own), whose exports limit the list, or {} for macOS's libraries, which export all of it."""
    flags, names = [], []
    for name, install in REEXPORT.items():
        if only and name not in only:
            continue
        symbols = lines(os.path.join(PORT, "reexport", name + ".txt"))
        if only.get(name):
            have = set(subprocess.check_output(["nm", "-gUj", only[name]], text=True).split())
            missing = [x for x in symbols if x not in have]
            if missing:
                print("%s does not export, not re-exported: %s" % (name, " ".join(missing)))
            symbols = [x for x in symbols if x in have]
        stub = os.path.join(out, "private", name + ".tbd")
        with open(stub, "w") as f:
            f.write("--- !tapi-tbd\ntbd-version: 4\ntargets: [ x86_64-macos ]\ninstall-name: '%s'\nexports:\n"
                    "  - targets: [ x86_64-macos ]\n    symbols: [ %s ]\n...\n"
                    % (install, ", ".join("'%s'" % x for x in symbols)))
        flags.append("-Wl,-weak_library," + stub)
        names += symbols
    listing = os.path.join(out, "private", "reexported.txt")
    with open(listing, "w") as f:
        f.write("\n".join(names) + "\n")
    return flags + ["-Wl,-reexported_symbols_list," + listing]


# /usr/lib/libcmark-gfm.dylib, which macOS's Foundation parses Markdown with (pearOS: thirdparty/cache-libs builds it)
CMARK = """attach_syntax_extension feed finish free new""".split()
CMARK = ["_cmark_parser_" + n for n in CMARK] + ["_cmark_node_" + n for n in (
    "first_child next parent free get_type get_type_string get_literal get_url get_title get_attributes "
    "get_heading_level get_fence_info get_list_type get_list_delim get_list_start get_start_line get_start_column "
    "get_end_line get_end_column get_list_marker").split()] + ["_cmark_find_syntax_extension", "_cmark_gfm_core_extensions_ensure_registered",
    "_cmark_gfm_extensions_get_table_columns", "_cmark_gfm_extensions_get_table_alignments",
    "_cmark_gfm_extensions_get_table_row_is_header"]


def cmark(out):
    stub = os.path.join(out, "private", "cmark.tbd")
    with open(stub, "w") as f:
        f.write("--- !tapi-tbd\ntbd-version: 4\ntargets: [ x86_64-macos ]\ninstall-name: '/usr/lib/libcmark-gfm.dylib'\n"
                "exports:\n  - targets: [ x86_64-macos ]\n    symbols: [ %s ]\n...\n" % ", ".join("'%s'" % x for x in CMARK))
    return ["-Wl,-weak_library," + stub]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("out")
    ap.add_argument("--cf", required=True)
    ap.add_argument("--deps", default=os.path.dirname(HERE))
    ap.add_argument("-j", type=int, default=4)
    ap.add_argument("--apple-reexports", action="store_true",
                    help="re-export what macOS's Foundation re-exports; needs libraries that export all of it (macOS's "
                         "own: pearOS's do not yet, and its loader then refuses the framework)")
    ap.add_argument("--combine", action="store_true",
                    help="the Combine conformances of the Swift overlay; pearOS's Combine loads a libswiftFoundation that "
                         "needs more of Foundation than there is, so not by default yet")
    ap.add_argument("--no-swift", action="store_true",
                    help="without the Swift overlay: for a pearOS root, whose libswiftDispatch brings in a "
                         "libswiftFoundation that needs URL loading symbols neither Foundation nor CFNetwork there has")
    ap.add_argument("--keep-going", action="store_true")
    ap.add_argument("--incremental", action="store_true", help="keep objects newer than their source")
    ap.add_argument("--reexport", action="append", default=[], metavar="NAME=LIBRARY",
                    help="re-export from this one of those libraries only, what the given build of it exports (pearOS' own, "
                         "e.g. CFNetwork=out/CFNetwork.framework/Versions/A/CFNetwork); may be repeated")
    a = ap.parse_args()
    only = dict(x.split("=", 1) for x in a.reexport)
    out = os.path.abspath(a.out)
    os.makedirs(os.path.join(out, "obj"), exist_ok=True)
    os.makedirs(os.path.join(out, "log"), exist_ok=True)
    sdk = subprocess.check_output(["xcrun", "--show-sdk-path"], text=True).strip()
    incs = private_headers(out, a.deps, sdk)

    skip = set(lines(os.path.join(PORT, "skip.txt")))
    sources = [os.path.join(DARLING, s) for s in darling_sources() if s not in skip]
    if os.path.isdir(os.path.join(PORT, "src")):
        sources += sorted(os.path.join(PORT, "src", f) for f in os.listdir(os.path.join(PORT, "src"))
                          if f.endswith((".m", ".c")))
    # classes that upstream keeps in darling-corefoundation and macOS keeps in Foundation
    sources += [os.path.join(HERE, "upstream", "darling-corefoundation", f)
                for f in ("NSError.m", "NSCharacterSet.m", "NSSharedKeyDictionary.m")]
    sources.append(os.path.join(HERE, "ours", "classes", "src", "NSPropertyListSerialization.m"))
    sources.append(os.path.join(HERE, "ours", "functions", "src", "NSSearchPaths.m"))
    flags = ["-arch", "x86_64", "-mmacosx-version-min=13.0", "-fno-objc-arc", "-fblocks", "-fobjc-exceptions", "-O2", "-g",
             "-DNSBUILDINGFOUNDATION=1", "-DINCLUDE_OBJC", "-DDEPLOYMENT_TARGET_MACOSX=1",
             "-D__CONSTANT_CFSTRINGS__=1", "-DOBJC_OLD_DISPATCH_PROTOTYPES=1", "-DDARLING=1", "-w", "-Wno-int-conversion"]
    for d in [os.path.join(PORT, "include"), os.path.join(DARLING, "include"), os.path.join(DARLING, "include", "Foundation"),
              os.path.join(DARLING, "src"), os.path.join(DARLING, "internal_include"),
              os.path.join(HERE, "ours", "classes", "include"), os.path.join(HERE, "upstream", "swift-cmark", "include"),
              os.path.join(HERE, "ours", "functions", "include")] + incs:
        flags += ["-I", d]
    flags += ["-idirafter", os.path.join(sdk, "usr/include/xpc"),
              "-iframework", os.path.join(sdk, "System/Library/Frameworks/Carbon.framework/Frameworks")]
    for h in ("CoreFoundation_Prefix.h", "macros.h"):
        flags += ["-include", os.path.join(CFHEADERS, h)]
    flags += ["-idirafter", os.path.join(sdk, "System/Library/Frameworks/CoreFoundation.framework/Headers")]
    flags += ["-include", os.path.join(PORT, "include", "pear_prefix.h")]

    def compile_one(src):
        obj = os.path.join(out, "obj", os.path.basename(src) + ".o")
        if a.incremental and os.path.exists(obj) and os.path.getmtime(obj) > os.path.getmtime(src):
            return src, obj, 0, ""
        lang = []
        if src.endswith(".tab.c"):
            lang = ["-x", "objective-c"]
        elif src.endswith(".c"):
            lang = ["-fexceptions"]
        r = subprocess.run(["clang", "-c"] + flags + FILE_FLAGS.get(os.path.basename(src), []) + lang + [src, "-o", obj], capture_output=True, text=True)
        with open(os.path.join(out, "log", os.path.basename(src) + ".log"), "w") as f:
            f.write(r.stderr)
        return src, obj, r.returncode, r.stderr

    objs, failed = [], []
    with concurrent.futures.ThreadPoolExecutor(a.j) as ex:
        for src, obj, rc, err in ex.map(compile_one, sources):
            if rc == 0:
                objs.append(obj)
            else:
                first = next((line for line in err.split("\n") if "error:" in line), err[:200])
                failed.append(first)
    print("compiled %d of %d" % (len(objs), len(sources)))
    for line in failed:
        print(line)
    if failed and not a.keep_going:
        sys.exit(1)

    cfdir = os.path.join(out, "CoreFoundation.framework", "Versions", "A")
    fdir = os.path.join(out, "Foundation.framework", "Versions", "C")
    for d in (cfdir, fdir):
        os.makedirs(d, exist_ok=True)
    cf = os.path.join(cfdir, "CoreFoundation")
    shutil.copy(a.cf, cf)
    subprocess.check_call(["codesign", "-s", "-", "-f", cf], stderr=subprocess.DEVNULL)
    for link, target in ((os.path.join(out, "CoreFoundation.framework", "CoreFoundation"), "Versions/A/CoreFoundation"),
                         (os.path.join(out, "Foundation.framework", "Foundation"), "Versions/C/Foundation")):
        if not os.path.islink(link):
            os.symlink(target, link)
    swift_objs, swift_link = ([], []) if a.no_swift else swift_overlay(out, sdk, a.incremental, a.combine, os.path.abspath(a.deps))
    cmd = ["clang", "-dynamiclib", "-arch", "x86_64", "-mmacosx-version-min=13.0", "-nostdlib", "-o", os.path.join(fdir, "Foundation"),
           "-install_name", "/System/Library/Frameworks/Foundation.framework/Versions/C/Foundation",
           "-compatibility_version", "300", "-current_version", "4040",
           "-Wl,-reexport_library," + cf, "-Wl,-reexport-lobjc", "-lSystem", "-licucore", "-lxml2", "-lcompression",
                      "-Wl,-undefined,dynamic_lookup", "-Wl,-not_for_dyld_shared_cache"] + cmark(out) + objs + swift_objs + swift_link + (reexports(out, only) if a.apple_reexports or only else ["-Wl,-weak_framework,CFNetwork"])
    subprocess.check_call(cmd)
    swift_stub(out, os.path.join(fdir, "Foundation"))


def swift_stub(out, foundation):
    """/usr/lib/swift/libswiftFoundation.dylib as macOS 26 has it: Foundation re-exported and two version symbols."""
    folder = os.path.join(out, "usr", "lib", "swift")
    os.makedirs(folder, exist_ok=True)
    source = os.path.join(PORT, "stub", "libswiftFoundation.c")
    subprocess.check_call(["clang", "-dynamiclib", "-arch", "x86_64", "-mmacosx-version-min=13.0", "-nostdlib",
                           "-install_name", "/usr/lib/swift/libswiftFoundation.dylib",
                           "-compatibility_version", "1", "-current_version", "120.100",
                           "-Wl,-not_for_dyld_shared_cache", "-Wl,-reexport_library," + foundation, "-lSystem",
                           "-o", os.path.join(folder, "libswiftFoundation.dylib"), source])


if __name__ == "__main__":
    main()
