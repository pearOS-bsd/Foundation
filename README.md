# Foundation

Foundation: the NS* classes.  Started in `SDK/foundation` (NSIndexPath, NSNull, NSSortDescriptor) and to be moved here.

**Status: started** — done: the exported C functions and string constants (`ours/functions`, see below), and a first `Foundation.framework` with classes (`tools/build.py`, `ours/port` over `upstream/darling-foundation`; not in the image; see `docs/development/FOUNDATION.md`).  It is one piece of a cache of our own for pearOS (see `docs/development/CACHE-LIBRARIES.md` in https://github.com/pearOS-bsd/docs).

Source: written from the behaviour of Foundation; swift-corelibs-foundation as a reference.

## Upstream sources (starting point)
`upstream/` holds unmodified source of other open projects (see [PROVENANCE.md](PROVENANCE.md): origin, commit, licence), taken so that this repository starts from working code instead of from nothing.  Our own work goes beside it, not inside it.
The survey of the projects these come from: https://github.com/pearOS-bsd/docs/blob/main/development/EXISTING-PROJECTS.md

## Our own work
`ours/` — the classes written back from the decompile (NSIndexPath, NSNull, NSSortDescriptor) with their tests; moved from `SDK/foundation`.

## `ours/functions`: Foundation's C functions and constants, compared with Apple's
125 of the 136 C-level symbols (functions and data, no classes) that our programs and the Mac application set import from Foundation: geometry and range functions, `NSStringFrom*`/`*FromString`, paths (`NSHomeDirectory`, `NSTemporaryDirectory`, `NSSearchPathForDirectoriesInDomains`), `NSLog`, and 78 string constants.  Written from the behaviour measured on macOS 26.7.2, not from Apple's code.

* `make -C ours/functions test` (macOS): runs the same inputs through Apple's functions and ours in one process and compares bit for bit: 2.78 million cases, 0 differences (listed exceptions: NaN rects, range overflow).  CI: `.github/workflows/functions-diff.yml` on a macOS runner.
* `make -C ours/functions interpose` builds `libpearFoundationFunctions.dylib`: with `DYLD_INSERT_LIBRARIES` dyld binds Apple's symbols to ours; Apple's own Calculator, Stickies and Font Book run on it (`test/run-app-interposed.sh`).  Nothing in `/System` is changed.
* `ours/classes`: NSIndexSet and NSMutableIndexSet, NSAffineTransform, NSUUID, NSAssertionHandler, the query part of NSProcessInfo, NSNotification and NSNotificationCenter, NSPropertyListSerialization, **NSData, NSMutableData and NSDate (2026-12-16)**, each with a differential test that applies the same operations to Apple's class and ours (`make -C ours/classes test`).  NSAssertionHandler and NSProcessInfo can also be installed on Apple's classes by the interposer.
* Details, the list of Apple behaviours found, what is missing: https://github.com/pearOS-bsd/docs/blob/main/development/FOUNDATION-FUNCTIONS.md
