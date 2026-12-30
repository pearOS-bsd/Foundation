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

// --- the collectable allocators of the retired garbage collector: plain memory ---------------------------------------

void *NSAllocateCollectable(NSUInteger size, NSUInteger options) { return calloc(1, size); }
void *NSReallocateCollectable(void *ptr, NSUInteger size, NSUInteger options) { return realloc(ptr, size); }
void *NSReallocateScannedUncollectable(void *ptr, NSUInteger size) { return realloc(ptr, size); }

BOOL NSIntersectsRange(NSRange a, NSRange b) { return NSIntersectionRange(a, b).length != 0; }

// NSDictionaryOfVariableBindings(a, b): "a, b" and the objects
NSDictionary *_NSDictionaryOfVariableBindings(NSString *names, id first, ...) {
    NSMutableDictionary *bindings = [NSMutableDictionary dictionary];
    va_list values;
    va_start(values, first);
    id value = first;
    for (NSString *name in [names componentsSeparatedByString:@","]) {
        if (!value) break;
        bindings[[name stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]]] = value;
        value = va_arg(values, id);
    }
    va_end(values);
    return bindings;
}

// --- an object made on first use: the slot holds the placeholder until then ------------------------------------------

id _NSFaultInObject(id *slot, id placeholder, id (^make)(void)) {
    if (*slot != placeholder) return *slot;
    id object = [make() retain];
    if (object == placeholder) {
        [object release];
    } else if (!__sync_bool_compare_and_swap((void **)slot, (void *)placeholder, (void *)object)) {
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
