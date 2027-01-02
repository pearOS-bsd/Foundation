// SPDX-License-Identifier: BSD-2-Clause
// Functions of Foundation that frameworks of the system import (measure: missing-symbols.tsv), written from the public
// documentation or, for the private ones, from what macOS's do (read with Zword).
#import <Foundation/Foundation.h>
#include <CoreFoundation/CoreFoundation.h>
#include <objc/runtime.h>
#include <errno.h>
#include <stdarg.h>
#include <stdio.h>
#include <string.h>
#include <sys/xattr.h>
#include <sys/stat.h>
#include <malloc/malloc.h>
#include <dlfcn.h>

// --- the collectable allocators of the retired garbage collector: plain memory ---------------------------------------

void *NSAllocateCollectable(NSUInteger size, NSUInteger options) { return calloc(1, size); }
void *NSReallocateCollectable(void *ptr, NSUInteger size, NSUInteger options) { return realloc(ptr, size); }
void *NSReallocateScannedUncollectable(void *ptr, NSUInteger size) { return realloc(ptr, size); }

BOOL NSIntersectsRange(NSRange a, NSRange b) { return NSIntersectionRange(a, b).length != 0; }

// --- an object made on first use: the slot holds the placeholder until then ------------------------------------------

id _NSFaultInObject(id *slot, id placeholder, id (^make)(void)) {
    if (*slot != placeholder) return *slot;
    id object = make(); // the block answers a retained object
    if (!__sync_bool_compare_and_swap((void **)slot, (void *)placeholder, (void *)object)) {
        [object release];
    }
    return *slot;
}

// --- file errors ----------------------------------------------------------------------------------------------------

NSError *_NSErrorWithFilePathAndErrno(NSInteger posixErrno, id pathOrURL, BOOL reading) {
    NSInteger code;
    switch (posixErrno) {
        case EFBIG: code = reading ? NSFileReadTooLargeError : NSFileWriteUnknownError; break;
        case ENOENT: code = reading ? NSFileReadNoSuchFileError : NSFileNoSuchFileError; break;
        case EPERM:
        case EACCES: code = reading ? NSFileReadNoPermissionError : NSFileWriteNoPermissionError; break;
        case ENAMETOOLONG: code = reading ? NSFileReadInvalidFileNameError : NSFileWriteInvalidFileNameError; break;
        case EDQUOT:
        case ENOSPC: code = reading ? NSFileReadUnknownError : NSFileWriteOutOfSpaceError; break;
        case EROFS: code = reading ? NSFileReadUnknownError : NSFileWriteVolumeReadOnlyError; break;
        case EEXIST: code = reading ? NSFileReadUnknownError : NSFileWriteFileExistsError; break;
        default: code = reading ? NSFileReadUnknownError : NSFileWriteUnknownError; break;
    }
    NSMutableDictionary *info = [NSMutableDictionary dictionary];
    if (pathOrURL) info[[pathOrURL isKindOfClass:[NSURL class]] ? NSURLErrorKey : NSFilePathErrorKey] = pathOrURL;
    info[NSUnderlyingErrorKey] = [NSError errorWithDomain:NSPOSIXErrorDomain code:posixErrno userInfo:nil];
    return [NSError errorWithDomain:NSCocoaErrorDomain code:code userInfo:info];
}

// --- the value of com.apple.TextEncoding: "IANA-NAME;CFStringEncoding" ----------------------------------------------

NSStringEncoding _NSEncodingFromDataForExtendedAttribute(NSData *data) {
    const NSStringEncoding none = 0xffffffff;
    if (!data) return none;
    const char *bytes = data.bytes, *end = bytes + data.length;
    const char *semi = memchr(bytes, ';', data.length);
    if (semi && semi < end - 1) {
        char number[100] = {0};
        size_t n = end - semi - 1;
        memcpy(number, semi + 1, n < 99 ? n : 99);
        unsigned encoding;
        if (sscanf(number, "%u", &encoding) == 1 && CFStringIsEncodingAvailable(encoding))
            return CFStringConvertEncodingToNSStringEncoding(encoding);
    }
    size_t length = (semi ? semi : end) - bytes;
    if (!length) return none;
    CFStringRef name = CFStringCreateWithBytes(NULL, (const UInt8 *)bytes, length, kCFStringEncodingUTF8, true);
    if (!name) return none;
    CFStringEncoding encoding = CFStringConvertIANACharSetNameToEncoding(name);
    CFRelease(name);
    return encoding == kCFStringEncodingInvalidId ? none : CFStringConvertEncodingToNSStringEncoding(encoding);
}

// --- extended attributes of an open file: name to NSData, for the names asked for that the file has -------------------

NSDictionary *_NSReadExtendedAttributesFromFileDescriptor(int fd, NSArray *names, BOOL failOnError, int *errorOut) {
    if (!names.count) return [NSDictionary dictionary];
    NSMutableDictionary *attributes = nil;
    for (NSString *name in names) {
        const char *key = name.UTF8String;
        ssize_t length = fgetxattr(fd, key, NULL, 0, 0, 0);
        if (length < 0) continue;
        NSMutableData *value = [NSMutableData dataWithLength:length];
        if (fgetxattr(fd, key, value.mutableBytes, length, 0, 0) != length) {
            if (!failOnError) continue;
            if (errorOut) *errorOut = errno;
            return nil;
        }
        if (!attributes) attributes = [NSMutableDictionary dictionary];
        attributes[name] = value;
    }
    return attributes;
}

// NSUserDefaults (NSUserDefaults_inDomain): a value of one domain, without the search list
@interface NSUserDefaults (PearInDomain)
@end
@implementation NSUserDefaults (PearInDomain)
- (id)objectForKey:(NSString *)key inDomain:(NSString *)domain {
    return [(id)CFPreferencesCopyAppValue((CFStringRef)key, (CFStringRef)domain) autorelease];
}
- (void)setObject:(id)value forKey:(NSString *)key inDomain:(NSString *)domain {
    CFPreferencesSetAppValue((CFStringRef)key, (CFPropertyListRef)value, (CFStringRef)domain);
}
- (void)removeObjectForKey:(NSString *)key inDomain:(NSString *)domain {
    CFPreferencesSetAppValue((CFStringRef)key, NULL, (CFStringRef)domain);
}
@end

// --- what AppKit imports besides (as macOS's Foundation does them) -------------------------------------------------

id _NSFaultInObjectWithCleanup(id *slot, id (^make)(void), SEL cleanup) {
    if (*slot) return *slot;
    id object = make();
    if (!__sync_bool_compare_and_swap((void **)slot, NULL, (void *)object) && object) [object performSelector:cleanup];
    return *slot;
}

id *NSAllocateObjectArray(NSUInteger count) {
    if (count >> 61) [NSException raise:NSMallocException format:@"NSAllocateObjectArray: %lu is too many", count];
    return calloc(count, sizeof(id));
}
void NSFreeObjectArray(id *array) { free(array); }

void NSZoneReallyFree(NSZone *zone, void *ptr) {
    if (zone) malloc_zone_free((malloc_zone_t *)zone, ptr);
    else free(ptr);
}

NSUInteger NSIntegralRectFlipOptions(NSUInteger options) {
    return (((options >> 2) & 0x20202) | (options & ~(NSUInteger)0xa0a0a)) + (NSUInteger)(options & 0x20202) * 4;
}

NSStringEncoding _NSDefaultFileSystemEncoding(void) { return NSUTF8StringEncoding; }

// NSExceptionHandling: one door in CoreFoundation
extern void *_CFDoExceptionOperation(long operation, void *function, void *context);
void *_NSAddAltHandler2(void *handler, void *context) { return _CFDoExceptionOperation(0x6e, handler, context); }
void _NSRemoveAltHandler2(void *token) { _CFDoExceptionOperation(0x6f, token, NULL); }
void *_NSExceptionHandlerCount(void) { return _CFDoExceptionOperation(0x82, NULL, NULL); }
void _NSRaiseError(void *exception) { _CFDoExceptionOperation(0x8c, exception, NULL); }

static NSError *pathError(NSInteger code, id pathOrURL, NSError *underlying) {
    NSMutableDictionary *info = [NSMutableDictionary dictionary];
    if (pathOrURL) info[[pathOrURL isKindOfClass:[NSURL class]] ? NSURLErrorKey : NSFilePathErrorKey] = pathOrURL;
    if (underlying) info[NSUnderlyingErrorKey] = underlying;
    return [NSError errorWithDomain:NSCocoaErrorDomain code:code userInfo:info];
}

NSError *_NSErrorWithFilePath(NSInteger code, id pathOrURL) { return pathError(code, pathOrURL, nil); }

// File Manager's OSStatus values: -34 dskFulErr, -43 fnfErr, -45 fLckdErr, -120 dirNFErr, -1425, -5000 afpAccessDenied
NSError *_NSErrorWithFilePathAndOSStatus(OSStatus status, id pathOrURL, BOOL reading) {
    NSInteger code;
    if (reading)
        code = status == -43 || status == -120 ? NSFileReadNoSuchFileError
             : status == -5000 ? NSFileReadNoPermissionError : NSFileReadUnknownError;
    else
        code = status == -34 || status == -1425 ? NSFileWriteOutOfSpaceError
             : status == -45 || status == -5000 ? NSFileWriteNoPermissionError : NSFileWriteUnknownError;
    return pathError(code, pathOrURL, [NSError errorWithDomain:NSOSStatusErrorDomain code:status userInfo:nil]);
}

// --- the NeXT file calls ---------------------------------------------------------------------------------------------

int _NXStatFile(NSString *path, struct stat *info) { return stat(path.fileSystemRepresentation, info); }

int _NXAccessFile(NSString *path, int mode) {
    NSFileManager *files = [NSFileManager defaultManager];
    if (!mode) return [files fileExistsAtPath:path] ? 0 : -1;
    BOOL ok = (mode & 4) ? [files isReadableFileAtPath:path] : YES;
    if (ok && (mode & 2)) ok = [files isWritableFileAtPath:path];
    if (ok && (mode & 1)) ok = [files isExecutableFileAtPath:path];
    return ok ? 0 : -1;
}

int _NXMakeDirs(NSString *path) {
    return [[NSFileManager defaultManager] createDirectoryAtPath:path withIntermediateDirectories:YES attributes:nil
                                                           error:NULL] ? 0 : -1;
}

// --- soft linking ----------------------------------------------------------------------------------------------------

extern void *_NSSoftLinkingLoadFramework(NSString *umbrella, NSString *name);

void *_NSSoftLinkingGetFrameworkFunction(NSString *umbrella, NSString *name, const char *function, void **handle) {
    if (!*handle) *handle = _NSSoftLinkingLoadFramework(umbrella, name);
    void *symbol = *handle ? dlsym(*handle, function) : NULL;
    if (!symbol) NSLog(@"no %s in %@", function, name);
    return symbol;
}

// no sandbox yet: the related item is accessible as it is
BOOL _NSFileSandboxingRequestRelatedItemExtension(NSURL *primary, NSURL *related) {
    return primary.isFileURL && related.isFileURL;
}

// the automatic grammar agreement attributes, which the AttributedString scopes name
NSString *const NSInflectionAgreementArgumentAttributeName = @"NSInflectionAgreementArgument";
NSString *const NSInflectionAgreementConceptAttributeName = @"NSInflectionAgreementConcept";
NSString *const NSInflectionReferentConceptAttributeName = @"NSInflectionReferentConcept";
NSString *const NSLocalizedNumberFormatAttributeName = @"NSLocalizedNumberFormat";
NSString *const NSInflectionRuleAttributeName = @"NSInflect";
NSString *const NSMorphologyAttributeName = @"NSMorphology";

// --- constants (values read on macOS 26.7.2) -------------------------------------------------------------------------

NSString *const NSMetadataQueryUpdateAddedItemsKey = @"kMDQueryUpdateAddedItems";
NSString *const NSMetadataQueryUpdateChangedItemsKey = @"kMDQueryUpdateChangedItems";
NSString *const NSMetadataQueryUpdateRemovedItemsKey = @"kMDQueryUpdateRemovedItems";
NSString *const NSItemProviderOptionsIssueSandboxExtensionKey = @"NSItemProviderOptionsIssueSandboxExtension";
