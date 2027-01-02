# Provenance — what was taken from other projects

Everything under `upstream/` is unmodified source of other open projects, copied for study and as the starting point of our implementation.  Each folder keeps the licence files it came with.  Our own changes are made outside `upstream/` (or marked in the file).  Sources only: binary files and files over 1 MB were left out.

| folder | origin | commit | licence | files |
|---|---|---|---|---|
| `upstream/ravynos-Foundation` | ravynsoft/ravynos Frameworks/Foundation | `60aa4ff4` | MIT (Cocotron by Christopher J. W. Lloyd and contributors; see LICENSE.txt) | 763 (6122 KB) |
| `upstream/darling-foundation` | darlinghq/darling-foundation (src, include, internal_include, export lists) | `26c9dde` | LGPL-2.1 (LICENSE), with files of GNUstep (LGPL-2.0+), swift-corelibs (Apache-2.0) and MIT parts, see THIRD-PARTY-NOTICES.md | unchanged |
| `upstream/darling-corefoundation` | darlinghq/darling-corefoundation: NSError.m, NSCharacterSet.m, NSSharedKeyDictionary.m | `d7c5893` | APSL 2.0 (APPLE_LICENSE); written by Apportable | unchanged |
| `upstream/darling-corefoundation-headers` | the headers of the same repository (symlinks into darlinghq/darling-swift-corelibs-foundation `bec43f6` copied as files) | `d7c5893` | APSL 2.0 / Apache-2.0 (LICENSE.swift-corelibs) | unchanged |

`tools/build.py` builds these sources without editing them: what has to differ is done with compiler options and the files in `ours/port`.  The built `Foundation` is an LGPL-2.1 library (dynamically linked, source in this repository).

## Files of darling-foundation changed for pearOS
Each change is marked "Modified for pearOS" in the file; behaviour checked by tests/parity against macOS.
NSData.m, NSValue.m (-description), NSPathStore.m, NSPathUtilities.m (-stringByAppendingPathExtension:),
NSStringPredicateOperator.m, NSSubstringPredicateOperator.m (predicate text), NSJSONSerialization.m (writer:
sorted keys, pretty layout, slash escape), NSDateFormatter.m (a style replaces the format), NSString.m (lossy ASCII).

Also changed (the wire form macOS 26's services accept: bplist17, plain method signatures; the target user of a connection): `NSXPCSerialization.c`, `NSXPCEncoder.m`, `NSXPCConnection.m`.

Also changed (argument types of NSInvocation read through public accessors): `NSXPCSerializationObjC.m`, `NSKeyedPortCoder.m`, `NSUnkeyedPortCoder.m`.

Also changed (`_NSSetLogCStringFunction`: a handler takes NSLog's messages in place of stderr): `NSLog.m`.  `+[NSOperation currentOperation]`: `NSOperation.m`.  A one word name is a family name: `NSPersonNameComponentsFormatter.m`.

## upstream/swift-foundation-overlay
| origin | tag, commit | licence |
|---|---|---|
| github.com/swiftlang/swift `stdlib/public/Darwin/Foundation` and its `stdlib/public/SwiftShims` headers (the last published Foundation overlay) | swift-5.3.3-RELEASE, a51d2fefc70a41cf765853739c5037c182bdaad9 | Apache-2.0 with Runtime Library Exception (LICENSE.txt) |

`URL.swift` (`init(string:)` percent-encodes for programs linked on or after macOS 14).  `Locale.swift` (coded with "current").  `Schedulers+Date.swift` (Date's Strideable members moved to ours).  `NSValue.swift` is the output of `utils/gyb` on `NSValue.swift.gyb`.  Changes for today's SDK and standard library, each
marked "Modified for pearOS": CoreFoundation imported instead of CoreGraphics; NSUInteger arguments converted (the headers
compiled as this module's own give UInt); `String(_cocoaString:)` declared by its symbol name (SPI today); empty
dictionaries bridged without the uninitialized-capacity initializer; `DataThunks.m` without `swift/Runtime/Config.h`.

## upstream/swift-foundation
swiftlang/swift-foundation, tag swift-6.3.3-RELEASE (Apache-2.0 with runtime library exception, LICENSE.md): a few
declarations in `Components.swift`, changed as its header says.

From the same swift-foundation tag, for AttributedString: the folder `AttributedString/` (of
`Sources/FoundationEssentials`), `CodableWithConfiguration.swift`, `LockedState.swift` and `String/StringBlocks.swift`.
Changes, marked "pearOS": the blocks under `FOUNDATION_FRAMEWORK` are compiled in `AttributeScope.swift`,
`AttributedStringAttribute.swift`, `AttributedStringAttributeStorage.swift`, `AttributedStringCodable.swift`,
`Conversion.swift` and
`FoundationAttributes.swift`; the private modules they import are replaced (`os`, `CollectionsInternal`,
`Foundation_Private`, `ReflectionInternal`: see `ours/port/swift/Scopes.swift`); left out, because their value types
are not open source: the Morphology, InflectionRule, AssumedFallbackInflection, InflectionAlternative,
PresentationIntent and MarkdownSourcePosition attributes and the two initializers from a Markdown source position.

## upstream/swift-collections
| origin | tag, commit | licence |
|---|---|---|
| github.com/apple/swift-collections, `Sources/RopeModule` and `Sources/InternalCollectionsUtilities` | 1.1.6, c11818f (the version swift-foundation 6.3.3 pins) | Apache-2.0 with Runtime Library Exception (LICENSE.txt) |

Unchanged.  `tools/build.py` compiles both folders as one module `_RopeModule` (it drops the import between them).

## upstream/darling-foundation: more changes (marked in the sources)
`NSNotification.m` (a subclass of NSNotification is allocated as itself), `NSLock.m` (`-[NSRecursiveLock isLocking]`),
`NSAppleEventDescriptor.m` (`_flushAEDesc`), `NSXPCConnection.m` and `NSXPCConnection_Private.h` (the endpoint setter
is `_setEndpoint:`), `NSXPCDecoder.h`/`NSXPCEncoder.h` (classes exported), `NSXPCDecoder.m`
(`beginReadingFromXPCObject:`).

## upstream/swift-foundation: sort comparators and notification messages
Same tag (swift-6.3.3-RELEASE): `Sort/` holds `SortComparator.swift` (of `Sources/FoundationEssentials`),
`SortDescriptor.swift`, `KeyPathComparator.swift` and `String+SortComparator.swift` (of
`Sources/FoundationInternationalization/String`); `NotificationCenter/` holds `MainActorMessage.swift`,
`AsyncMessage.swift`, `NotificationCenterMessage.swift` and `ActorQueueManager.swift`.  Changes, marked "pearOS": the
blocks under `FOUNDATION_FRAMEWORK` are compiled, the private modules are left out and `os_log` / `Logger` calls are
`NSLog`.  What they take from Foundation's private side is in `ours/port/swift/Notifications.swift`.

## upstream/darling-foundation: file coordination
`NSFileCoordinator.m`: when the coordination service does not exist (the XPC reply is an error), access is granted;
before, every coordinated read and write failed.

## upstream/darling-foundation: growth of NSMutableData
`NSData.m` (`_nsdataNextCapacity`): the capacities macOS gives a growing NSMutableData.

## upstream/darling-foundation: what AppKit saves and opens documents with
`NSFileCoordinator.m`: the private asynchronous and synchronous `coordinate...byAccessor:` forms whose accessor ends
the access.  `NSFileWrapper.m`: `NSInternalForAppKit` (safe save through a replacement directory, and the type and icon UIFoundation asks an
attachment's wrapper for).
`NSFileVersion.m`: `_permanentVersionStorageSupportedForURL:temporaryStorageIdentifier:error:`.
`NSXPCSerialization.c`: a dictionary or array that a bplist17 refers back to is decoded.

## upstream/swift-foundation: string expressions of predicates
`Predicate/Expressions/StringComparison.swift` and `Predicate+Description.swift`: `StringCaseInsensitiveCompare` is
compiled, and `StringLocalizedStandardContains` is added (ours, marked "pearOS").

## upstream/swift-foundation: format styles, recurrence rules, Locale components
Same tag (swift-6.3.3-RELEASE).  `Formatting/` (of `Sources/FoundationEssentials/Formatting`,
`Sources/FoundationInternationalization/Formatting`, and `Calendar_Recurrence.swift`, `RecurrenceRule.swift` of
`Calendar`), `ICU/`, `Locale/` (`Locale+Components.swift`, `Locale+Language.swift`, `Locale+Components_ICU.swift`),
`Calendar/` (`Calendar_Enumerate.swift`, `Date+FormatStyle.swift`), `Buffers/` (`OutputBuffer.swift`, `BufferView*.swift`),
`Utils/` (`Date+ICU.swift`, `Duration+Utils.swift`, `RangeExpression.swift`, `Measurement+FormatStyle+Stub.swift`).
Changes, marked "Modified for pearOS": `FoundationEssentials.X` is `Foundation.X`; `String(_utf16:count:)` is the standard
library's decoding; no attributed byte counts; the public `DateComponents` initializer; no stub types beside
`Measurement.FormatStyle`.  Upstream's own `Calendar` and `Locale` are not taken: the format styles run over the overlay's
(`ours/port/swift/Calendars.swift`, `Locales.swift`).  The overlay's `Calendar.Component` has the three newer cases, its
`Calendar` enums are `Codable`, and `DateComponents` has `dayOfYear` and `isRepeatedDay` (not in `==`, hash or coding).
The ICU functions come from the module map of swift-foundation-icu (in the CoreFoundation repository), linked with
`libicucore`.

Also taken for this: `Predicate/LocalizedString.swift`, and `PredicateExpressions.PredicateEvaluation` is compiled outside
`FOUNDATION_FRAMEWORK`.

## upstream/darling-foundation: large XPC data, UTI predicates, full user name
`NSData.m`: under NSXPCCoder, data longer than 65525 bytes is encoded as an XPC object under `NS.xpcdata`, as macOS does.
`NSPredicateOperator.m`, `NSPredicateLexer.lm`, `NSPredicateParser.ym` (generated files rebuilt with bison 3.8.2 and flex
2.6.4): the operators `UTI-EQUALS` (1100) and `UTI-CONFORMS-TO` (1101); the operator class is ours
(`ours/port/src/NSUTIPredicateOperator.m`).  `NSPathUtilities.m`: `NSFullUserName` is the account's GECOS name.

## upstream/darling-foundation: search paths and the trash
`NSPathUtilities.m`: `NSSearchPathForDirectoriesInDomains` removed; ours (`ours/functions/src/NSSearchPaths.m`, the
table measured on macOS 26.7.2) is built instead, so the trash (102) and the home folder (103) are there.
`NSFileManager.m`: the trash comes from those paths; "/" has the home folder's trash (system and data volume are one
volume group).
`NSKeyedUnarchiver.m`, `NSKeyedArchiver.h`: `_currentUniqueIdentifier` as macOS (Terminal's nib loading).
`NSKeyValueObserving.m`: observing an NSURL does not swap its class (Terminal observes one).
`NSXPCConnection.m`: `-[NSXPCListener _setQueue:]` (System Settings).
`ours/port/src/PearCategories.m`: private formatter methods NSCell asks (observed on macOS 26.7.2).

## upstream/swift-cmark (headers only)
`swiftlang/swift-cmark`, branch `gfm`, commit 437611671145d47e6d9679761b8a5987766f4ae5 (BSD-2-Clause and the other
licences in `COPYING`): the public headers, unchanged, so that `ours/port/src/PearMarkdown.m` can call
`/usr/lib/libcmark-gfm.dylib` (macOS's; on pearOS built from the same commit by `thirdparty/cache-libs`).

## upstream/darling-foundation: Markdown
`NSPresentationIntent.m`: `indentationLevel` and `description` as macOS 26.7.2.  `NSAttributedStringMarkdown.m`: the
initializer returns the mutable string the parser built, as macOS does.

## upstream/swift-foundation: Markdown attributes
`FoundationAttributes.swift`: the `presentationIntent`, `markdownSourcePosition` and `inflectionAlternative` members of
the Foundation scope, whose types are ours (`ours/port/swift/Markdown.swift`).

## upstream/darling-foundation: observed objects going away, formatter generations, two directories
`NSKeyValueObserving.m`: observers left on a deallocated object are dropped silently, as macOS since 10.13; a class
with its own observation info accessors raises.  `NSNumberFormatter.m`, `NSDateFormatter.m` and their headers:
`_cacheGenerationCount` counts the settings changes.  `NSFileManager.m`: `URLForDirectory:` of all applications and
all libraries in the system domain.

## upstream/darling-foundation: NSByteCountFormatter coding
`NSByteCountFormatter.m`: `initWithCoder:` / `encodeWithCoder:` with macOS's keys (Disk Utility's capacity box, a
formatter from its nib).
